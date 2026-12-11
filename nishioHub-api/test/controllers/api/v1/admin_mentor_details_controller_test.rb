require 'test_helper'
class Api::V1::AdminMentorDetailsControllerTest < ActionDispatch::IntegrationTest
  setup do
    SystemSetting.current.update!(values: SystemSetting::DEFAULTS)
    @admin = create_user(role: create_role('admin'), email: 'mentor-details-admin@example.test')
    @mentor = create_mentor
    @mentee = create_mentee
    @headers = auth_headers(@admin)
    @path = "/api/v1/admin/mentors/#{@mentor.id}"
  end

  test 'mentor details display only recorded profile information and show missing engagement honestly' do
    @mentor.mentor_profile.update!(education: [{ degree: 'BSc Computer Science', institution: 'Makerere University', year: '2021' }], bio: 'Supporting learners in technology.')
    get @path, headers: @headers
    assert_response :ok
    body = response.parsed_body
    assert_equal @mentor.id, body.dig('mentor', 'id')
    assert_equal 'Austin, US', body['location']
    assert_equal 'BSc Computer Science', body['education'].first['degree']
    assert_equal 'Supporting learners in technology.', body.dig('mentor', 'profile', 'bio')
    assert_nil body['background_checked']
    assert_nil body.dig('stats', 'engagement')
    assert_nil body.dig('stats', 'rating')
    assert_nil body['application']
    assert_equal 6, body.dig('performance', 'trend').size
    assert_not_includes response.body, 'birth_date'
    assert_not_includes response.body, 'identity_document'
  end

  test 'overview and records are derived from sessions assignments mentees reviews and audits' do
    @mentee.create_mentee_profile!(assigned_mentor: @mentor, school: 'Nishio School')
    @mentee.update_columns(last_active_at: Time.current)
    program = PlatformProgram.create!(title: 'Digital Program', status: 'active')
    program.program_mentor_assignments.create!(user: @mentor)
    service = create_service(mentor: @mentor, title: 'Practical Technology')
    booking = create_booking(service: service, mentor: @mentor, mentee: @mentee, status: 'completed', scheduled_at: 2.days.ago)
    booking.update!(platform_program: program)
    booking.create_review!(service: service, mentor: @mentor, mentee: @mentee, rating: 5, comment: 'Helpful practical mentoring.')
    Administration.audit!(@admin, 'mentor.profile_updated', @mentor, { private_test: 'Not exposed in the activity feed' })
    get @path, headers: @headers
    assert_response :ok
    body = response.parsed_body
    assert_equal 1, body.dig('stats', 'mentees')
    assert_equal 1, body.dig('stats', 'sessions')
    assert_equal 1, body.dig('stats', 'programs')
    assert_equal 100, body.dig('stats', 'engagement')
    assert_equal 5.0, body.dig('stats', 'rating')
    assert_equal 1, body.dig('stats', 'review_count')
    assert_equal booking.id, body['sessions'].first['id']
    assert_equal program.title, body['sessions'].first['program']
    assert_equal 'Helpful practical mentoring.', body['reviews'].first['comment']
    %w[sessions mentees programs reviews activity].each do |kind|
      get "#{@path}/records/#{kind}", headers: @headers
      assert_response :ok
      assert_equal 1, response.parsed_body.dig('meta', 'total')
      assert_equal 1, response.parsed_body['items'].size
    end
    assert_not_includes response.body, 'Not exposed in the activity feed'
    get "#{@path}/records/sessions", headers: @headers, params: { q: '%' }
    assert_empty response.parsed_body['items']
    get "#{@path}/records/unsupported", headers: @headers
    assert_response :unprocessable_entity
    get "#{@path}/records/sessions", headers: @headers, params: { page: 'bad' }
    assert_response :unprocessable_entity
  end

  test 'mentor details and record endpoints require users read access and mentor role' do
    get @path
    assert_response :unauthorized
    get @path, headers: auth_headers(@mentee)
    assert_response :forbidden
    get "/api/v1/admin/mentors/#{@mentee.id}", headers: @headers
    assert_response :not_found
    @admin.role.update!(permissions: ['dashboard.read'])
    get @path, headers: @headers
    assert_response :forbidden
    get "#{@path}/records/reviews", headers: @headers
    assert_response :forbidden
  end

  test 'photo changes preserve the old photo on invalid input require permission and reject stale revisions' do
    profile = @mentor.mentor_profile
    version = profile.updated_at.iso8601(6)
    file = Rack::Test::UploadedFile.new(Rails.root.join('test/fixtures/files/valid_avatar.png'), 'image/png')
    patch "#{@path}/avatar", headers: @headers, params: { avatar: file, version: version }
    assert_response :ok
    assert profile.reload.avatar.attached?
    assert_match %r{/rails/active_storage/blobs/proxy/}, response.parsed_body['avatar']
    blob = profile.avatar.blob.id
    invalid = Rack::Test::UploadedFile.new(Rails.root.join('test/fixtures/files/notes.txt'), 'text/plain')
    patch "#{@path}/avatar", headers: @headers, params: { avatar: invalid, version: profile.updated_at.iso8601(6) }
    assert_response :unprocessable_entity
    assert_equal blob, profile.reload.avatar.blob.id
    file = Rack::Test::UploadedFile.new(Rails.root.join('test/fixtures/files/valid_avatar.png'), 'image/png')
    patch "#{@path}/avatar", headers: @headers, params: { avatar: file, version: version }
    assert_response :conflict
    assert AdministrationAudit.exists?(action: 'mentor.photo_updated', target_id: @mentor.id)
    @admin.role.update!(permissions: ['users.read'])
    patch "#{@path}/avatar", headers: @headers, params: { avatar: file, version: profile.updated_at.iso8601(6) }
    assert_response :forbidden
  end
end
