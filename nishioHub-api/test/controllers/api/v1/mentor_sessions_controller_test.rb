require 'test_helper'
require 'csv'
class Api::V1::MentorSessionsControllerTest < ActionDispatch::IntegrationTest
  ROOT = '/api/v1/mentor/sessions'
  setup do
    SystemSetting.current.update!(values: SystemSetting::DEFAULTS)
    @mentor = create_mentor(email: 'session-owner@example.test')
    @other = create_mentor(email: 'session-other@example.test')
    @learner = create_mentee(email: 'session-learner@example.test')
    @second = create_mentee(email: 'session-second@example.test')
    @stranger = create_mentee(email: 'session-stranger@example.test')
    [@learner, @second].each { |user| user.create_mentee_profile!(assigned_mentor: @mentor) }
    @service = create_service(mentor: @mentor)
    @booking = create_booking(service: @service, mentor: @mentor, mentee: @learner, status: 'confirmed', payment_status: 'completed', scheduled_at: 3.days.from_now)
    @other_booking = create_booking(service: create_service(mentor: @other, title: 'Other Mentor Private Session'), mentor: @other, mentee: @stranger)
    @headers = auth_headers(@mentor)
  end
  def body = response.parsed_body
  def draft(**changes)
    { title: 'Build confidence and set goals', description: 'Reflect on progress and agree practical next steps.', category_id: @service.category_id,
      mentee_ids: [@learner.id, @second.id], scheduled_at: 5.days.from_now.change(hour: 10).iso8601,
      duration: 60, format: 'online', location: '', meeting_url: 'https://example.com/meeting', objectives: ['Choose two practical next steps'], tags: ['Career'] }.merge(changes)
  end
  def schedule_record(**changes)
    post ROOT, headers: @headers, params: { session: draft(**changes) }, as: :json
    assert_response :created
    Booking.find(body['id'])
  end
  def version(booking) = booking.reload.updated_at.iso8601(6)
  def set_status(booking, status, revision = version(booking))
    patch "#{ROOT}/#{booking.id}/status", headers: @headers, params: { session: { status: status, updated_at: revision } }, as: :json
  end

  test 'mentor access is required and every lookup is scoped to the owner' do
    get ROOT
    assert_response :unauthorized
    get ROOT, headers: auth_headers(@learner)
    assert_response :forbidden
    get ROOT, headers: @headers, params: { mentor_id: @other.id }
    assert_response :ok
    assert_equal [@booking.id], body['items'].map { |row| row['id'] }
    assert_equal 1, body.dig('stats', 'total')
    refute_includes response.body, 'Other Mentor Private'
    get "#{ROOT}/#{@other_booking.id}", headers: @headers
    assert_response :not_found
    get "#{ROOT}/#{@other_booking.id}/sections/attendees", headers: @headers
    assert_response :not_found
    patch "#{ROOT}/#{@other_booking.id}/status", headers: @headers, params: { session: { status: 'confirmed', updated_at: version(@other_booking) } }, as: :json
    assert_response :not_found
    post "#{ROOT}/#{@other_booking.id}/assets", headers: @headers, params: { asset: { kind: 'material', title: 'Blocked', url: 'https://example.com' } }, as: :json
    assert_response :not_found
  end

  test 'list filters sorts exports and paginates using only owned sessions' do
    free = schedule_record(title: '=SUM(1,2)')
    get ROOT, headers: @headers, params: { q: 'confidence' }
    assert_response :ok
    assert_empty body['items']
    get ROOT, headers: @headers, params: { tab: 'upcoming', format: 'online', direction: 'asc', per_page: 5 }
    assert_response :ok
    assert_equal [@booking.id, free.id], body['items'].map { |row| row['id'] }
    get "#{ROOT}/export", headers: @headers
    assert_response :ok
    assert_includes response.body, "'=SUM(1,2)"
    refute_includes response.body, 'Other Mentor Private'
    get ROOT, headers: @headers, params: { per_page: 10000 }
    assert_response :unprocessable_entity
    get ROOT, headers: @headers, params: { tab: 'invalid' }
    assert_response :unprocessable_entity
  end

  test 'mentor schedules an individual or group complimentary session and cannot impersonate another mentor' do
    booking = schedule_record
    assert_equal @mentor.id, booking.mentor_id
    assert_equal 0, booking.total_price
    assert_equal 'confirmed', booking.status
    assert_equal [@learner.id, @second.id].sort, booking.booking_participants.pluck(:user_id).sort
    assert_equal ['Choose two practical next steps'], booking.objectives
    assert_equal 2, body['attendees']
    assert EmailDelivery.where(event: 'session_updated', source_type: 'Booking', source_id: booking.id, user: @second).exists?
    assert_equal @mentor.id, booking.service.mentor_id
    refute booking.service.is_active?
    post ROOT, headers: @headers, params: { session: draft(mentor_id: @other.id, scheduled_at: 7.days.from_now.iso8601) }, as: :json
    assert_response :forbidden
    post ROOT, headers: @headers, params: { session: draft(mentee_ids: [@stranger.id], scheduled_at: 8.days.from_now.iso8601) }, as: :json
    assert_response :unprocessable_entity
    assert_equal 1, @mentor.mentor_bookings.where(total_price: 0).count
  end

  test 'program scheduling requires mentor assignment learner enrollment date validity and no overlaps' do
    program = PlatformProgram.create!(title: 'Program We Share', status: 'active', starts_on: Date.current, ends_on: Date.current + 90)
    post ROOT, headers: @headers, params: { session: draft(program_id: program.id) }, as: :json
    assert_response :forbidden
    program.program_mentor_assignments.create!(user: @mentor)
    post ROOT, headers: @headers, params: { session: draft(program_id: program.id) }, as: :json
    assert_response :unprocessable_entity
    [@learner, @second].each { |user| program.program_memberships.create!(user: user) }
    booking = schedule_record(program_id: program.id)
    assert_equal program.id, booking.platform_program_id
    post ROOT, headers: @headers, params: { session: draft(program_id: program.id) }, as: :json
    assert_response :unprocessable_entity
    assert_includes response.body, 'already has a session'
    assert_no_difference('Booking.count') do
      post ROOT, headers: @headers, params: { session: draft(scheduled_at: 1.day.ago.iso8601) }, as: :json
      assert_response :unprocessable_entity
      post ROOT, headers: @headers, params: { session: draft(duration: 241, scheduled_at: 10.days.from_now.iso8601) }, as: :json
      assert_response :unprocessable_entity
      post ROOT, headers: @headers, params: { session: draft(format: 'on_site', location: '', scheduled_at: 10.days.from_now.iso8601) }, as: :json
      assert_response :unprocessable_entity
    end
  end

  test 'rescheduling is versioned and preserves a paid booking service price and participants' do
    old_version = version(@booking)
    patch "#{ROOT}/#{@booking.id}", headers: @headers, params: { session: draft(mentee_ids: [@learner.id], scheduled_at: 4.days.from_now.iso8601, updated_at: old_version) }, as: :json
    assert_response :ok
    assert_equal @service.id, @booking.reload.service_id
    assert_equal @service.price, @booking.total_price
    assert_equal 'completed', @booking.payment_status
    patch "#{ROOT}/#{@booking.id}", headers: @headers, params: { session: draft(mentee_ids: [@learner.id], updated_at: old_version) }, as: :json
    assert_response :conflict
    patch "#{ROOT}/#{@booking.id}", headers: @headers, params: { session: draft(updated_at: version(@booking)) }, as: :json
    assert_response :unprocessable_entity
    assert_equal [@learner.id], @booking.booking_participants.pluck(:user_id)
  end

  test 'requests require verified payment and single learner sessions cannot be completed early' do
    @booking.update!(status: 'pending', payment_status: 'pending')
    set_status(@booking, 'confirmed')
    assert_response :payment_required
    @booking.update!(payment_status: 'completed')
    set_status(@booking, 'confirmed')
    assert_response :ok
    set_status(@booking, 'completed')
    assert_response :unprocessable_entity
    @booking.update!(scheduled_at: 2.hours.ago)
    set_status(@booking, 'completed')
    assert_response :ok
    assert_equal 'completed', @booking.reload.status
    set_status(@booking, 'confirmed')
    assert_response :unprocessable_entity
  end

  test 'attendance distinguishes present absent and unrecorded with revision and participant checks' do
    person = @booking.booking_participants.first
    patch "#{ROOT}/#{@booking.id}/participants/#{person.id}", headers: @headers, params: { attendance: { attended: true, updated_at: version(@booking) } }, as: :json
    assert_response :unprocessable_entity
    @booking.update!(scheduled_at: 1.hour.ago)
    stale = version(@booking)
    [true, false, nil].each do |value|
      patch "#{ROOT}/#{@booking.id}/participants/#{person.id}", headers: @headers, params: { attendance: { attended: value, updated_at: version(@booking) } }, as: :json
      assert_response :no_content
      value.nil? ? assert_nil(person.reload.attended) : assert_equal(value, person.reload.attended)
    end
    patch "#{ROOT}/#{@booking.id}/participants/#{person.id}", headers: @headers, params: { attendance: { attended: true, updated_at: stale } }, as: :json
    assert_response :conflict
    patch "#{ROOT}/#{@booking.id}/participants/#{@other_booking.booking_participants.first.id}", headers: @headers, params: { attendance: { attended: true, updated_at: version(@booking) } }, as: :json
    assert_response :not_found
  end

  test 'assets use real files support learner access and are scoped and versioned' do
    file = Rack::Test::UploadedFile.new(StringIO.new('%PDF-1.4 Mentor worksheet'), 'application/pdf', original_filename: 'worksheet.pdf')
    post "#{ROOT}/#{@booking.id}/assets", headers: @headers, params: { asset: { kind: 'material', title: 'Worksheet', file: file } }
    assert_response :created
    item = @booking.session_assets.find(body['id'])
    get "#{ROOT}/#{@booking.id}/assets/#{item.id}/file", headers: @headers
    assert_response :ok
    assert_equal '%PDF-1.4 Mentor worksheet', response.body
    get "/api/v1/bookings/#{@booking.id}/session-content", headers: auth_headers(@learner)
    assert_response :ok
    assert_equal ['Worksheet'], body['assets'].map { |asset| asset['title'] }
    get "#{ROOT}/#{@other_booking.id}/assets/#{item.id}/file", headers: @headers
    assert_response :not_found
    post "#{ROOT}/#{@booking.id}/assets", headers: @headers, params: { asset: { kind: 'recording', title: 'Recording', url: 'https://www.youtube.com/watch?v=test' } }, as: :json
    assert_response :created
    recording_id = body['id']
    post "#{ROOT}/#{@booking.id}/assets/#{recording_id}/access", headers: @headers
    assert_response :ok
    assert_equal 'https://www.youtube.com/watch?v=test', body['url']
    delete "#{ROOT}/#{@booking.id}/assets/#{item.id}", headers: @headers, params: { lock_version: 999 }, as: :json
    assert_response :conflict
    delete "#{ROOT}/#{@booking.id}/assets/#{item.id}", headers: @headers, params: { lock_version: item.lock_version }, as: :json
    assert_response :no_content
    refute item.reload.is_active?
    post "#{ROOT}/#{@booking.id}/assets", headers: @headers, params: { asset: { kind: 'material', title: 'Bad URL', url: 'javascript:alert(1)' } }, as: :json
    assert_response :unprocessable_entity
  end

  test 'banner upload persists bytes and rejects invalid files without removing the previous banner' do
    file = Rack::Test::UploadedFile.new(file_fixture('branding.png'), 'image/png')
    patch "#{ROOT}/#{@booking.id}/cover", headers: @headers, params: { cover: { file: file, updated_at: version(@booking) } }
    assert_response :ok
    assert @booking.reload.cover.attached?
    assert_equal File.binread(file_fixture('branding.png')), @booking.cover.download
    assert body['cover'].present?
    prior = @booking.cover.blob_id
    bad = Rack::Test::UploadedFile.new(StringIO.new('not an image'), 'image/png', original_filename: 'invalid.png')
    patch "#{ROOT}/#{@booking.id}/cover", headers: @headers, params: { cover: { file: bad, updated_at: version(@booking) } }
    assert_response :unprocessable_entity
    assert_equal prior, @booking.reload.cover.blob_id
  end

  test 'notes remain author scoped and learner feedback is read only for the mentor' do
    private_note = @booking.session_notes.create!(author: @other, author_name: @other.full_name, body: 'Administrator private note')
    post "#{ROOT}/#{@booking.id}/notes", headers: @headers, params: { note: { body: 'Prepare two practical exercises.' } }, as: :json
    assert_response :no_content
    note = @booking.session_notes.find_by!(author: @mentor)
    get "#{ROOT}/#{@booking.id}/sections/notes", headers: @headers
    assert_response :ok
    assert_equal [note.id], body['items'].map { |item| item['id'] }
    refute_includes response.body, 'Administrator private note'
    patch "#{ROOT}/#{@booking.id}/notes/#{private_note.id}", headers: @headers, params: { note: { body: 'Forbidden', lock_version: private_note.lock_version } }, as: :json
    assert_response :not_found
    patch "#{ROOT}/#{@booking.id}/notes/#{note.id}", headers: @headers, params: { note: { body: 'Updated reflection', lock_version: note.lock_version } }, as: :json
    assert_response :no_content
    assert_equal 'Updated reflection', note.reload.body
    @booking.session_feedbacks.create!(user: @learner, rating: 5, comment: 'Useful session')
    get "#{ROOT}/#{@booking.id}/sections/feedback", headers: @headers
    assert_response :ok
    assert_equal ['Useful session'], body['items'].map { |item| item['comment'] }
  end

  test 'follow up is idempotent and respects learner notification preferences' do
    @booking.update!(scheduled_at: 2.hours.ago)
    @booking.booking_participants.create!(user: @second)
    @second.create_notification_preference!(mentorship: false)
    payload = { follow_up: { message: 'Practice the next steps we discussed.', request_key: SecureRandom.uuid } }
    post "#{ROOT}/#{@booking.id}/follow-up", headers: @headers, params: payload, as: :json
    assert_response :ok
    assert_equal 1, body['delivered']
    assert_equal 1, body['skipped']
    assert_no_difference(['Notification.count', 'EmailDelivery.count']) do
      post "#{ROOT}/#{@booking.id}/follow-up", headers: @headers, params: payload, as: :json
      assert_response :ok
      assert_equal 1, body['delivered']
    end
    post "#{ROOT}/#{@other_booking.id}/follow-up", headers: @headers, params: payload, as: :json
    assert_response :not_found
  end

  test 'paused scheduling and unsafe metadata do not create sessions' do
    SystemSetting.current.update!(values: SystemSetting.config.merge('matching_enabled' => false))
    assert_no_difference('Booking.count') do
      post ROOT, headers: @headers, params: { session: draft }, as: :json
      assert_response :forbidden
    end
    SystemSetting.current.update!(values: SystemSetting::DEFAULTS)
    assert_no_difference('Booking.count') do
      post ROOT, headers: @headers, params: { session: draft(objectives: 'bad') }, as: :json
      assert_response :unprocessable_entity
      post ROOT, headers: @headers, params: { session: draft(meeting_url: 'javascript:alert(1)') }, as: :json
      assert_response :unprocessable_entity
    end
  end
end
