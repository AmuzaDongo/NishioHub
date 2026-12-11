require 'test_helper'

class Api::V1::AdminMentorsControllerTest < ActionDispatch::IntegrationTest
  setup do
    SystemSetting.current.update!(values: SystemSetting::DEFAULTS)
    @admin = create_user(role: create_role('admin'), email: 'mentor-manager@example.test')
    @mentor = create_mentor
    @mentee = create_mentee
    @headers = auth_headers(@admin)
    @missing = create_user(role: create_role('mentor'), email: 'missing-profile@example.test')
  end

  def creation_payload(extra = {})
    { account: { full_name: 'New Mentor', email: 'new-mentor@example.test', phone_number: '+256 772 123 456', affiliation: 'Learning Centre', password: 'MentorInitial123' }, title: 'Career Mentor', bio: 'Helping learners build confidence.', years_of_experience: 4, industry: 'Education', skills: ['Leadership', 'Career guidance'], languages: ['English'], mentorship_formats: ['online'] }.merge(extra)
  end

  test 'creating a mentor saves the account and profile together with safe defaults' do
    @admin.role.update!(permissions: %w[users.read users.create])
    post '/api/v1/admin/mentors', headers: @headers, params: { profile: creation_payload(account: creation_payload[:account].merge(role_ids: [@admin.role_id], is_verified: true), is_verified: true, is_published: true, accepting_bookings: true) }, as: :json
    assert_response :created
    user = User.find(response.parsed_body['id'])
    assert_equal 'mentor', user.role.canonical_name
    assert_equal ['mentor'], user.effective_roles.map(&:canonical_name)
    assert_equal '+256772123456', user.phone_number
    assert user.is_active?
    assert_not user.is_verified?
    assert user.authenticate('MentorInitial123')
    profile = user.mentor_profile
    assert_equal 'Career Mentor', profile.title
    assert_equal ['Career guidance', 'Leadership'], profile.skills.order(:name).pluck(:name)
    assert_equal ['English'], profile.languages
    assert_not profile.is_verified?
    assert_not profile.is_published?
    assert_not profile.accepting_bookings?
    assert AdministrationAudit.exists?(action: 'mentor.created', target_id: user.id)
    assert_not_includes response.body, 'MentorInitial123'
    assert_not_includes AdministrationAudit.where(target_id: user.id).pluck(:changeset).to_s, 'MentorInitial123'
  end

  test 'invalid mentor creation rolls back the account and requires create permission' do
    assert_no_difference ['User.count', 'MentorProfile.count', 'AdministrationAudit.count'] do
      post '/api/v1/admin/mentors', headers: @headers, params: { profile: creation_payload(title: '') }, as: :json
      assert_response :unprocessable_entity
    end
    post '/api/v1/admin/mentors', headers: @headers, params: { profile: creation_payload(account: creation_payload[:account].merge(email: @mentor.email)) }, as: :json
    assert_response :unprocessable_entity
    post '/api/v1/admin/mentors', headers: @headers, params: { profile: creation_payload(account: creation_payload[:account].merge(phone_number: 'bad')) }, as: :json
    assert_response :unprocessable_entity
    @admin.role.update!(permissions: %w[users.read users.update])
    assert_no_difference 'User.count' do
      post '/api/v1/admin/mentors', headers: @headers, params: { profile: creation_payload }, as: :json
      assert_response :forbidden
    end
  end

  test 'mentor management requires administrator access and users read permission' do
    get '/api/v1/admin/mentors'
    assert_response :unauthorized
    [@mentor, @mentee].each do |user|
      get '/api/v1/admin/mentors', headers: auth_headers(user)
      assert_response :forbidden
    end
    @admin.role.update!(permissions: ['dashboard.read'])
    get '/api/v1/admin/mentors', headers: @headers
    assert_response :forbidden
  end

  test 'listing includes additional mentor roles once with counts derived from assignments sessions and reviews' do
    @mentee.additional_roles << @mentor.role
    program = PlatformProgram.create!(title: 'Leadership')
    program.program_mentor_assignments.create!(user: @mentor)
    @mentee.create_mentee_profile!(assigned_mentor: @mentor)
    service = create_service(mentor: @mentor)
    booking = create_booking(service: service, mentor: @mentor, mentee: @mentee, status: 'completed')
    booking.create_review!(service: service, mentor: @mentor, mentee: @mentee, rating: 4, comment: 'Helpful guidance')
    get '/api/v1/admin/mentors', headers: @headers
    assert_response :ok
    body = response.parsed_body
    assert_equal 3, body.dig('meta', 'total')
    assert_equal 2, body.dig('stats', 'missing')
    row = body['items'].find { |item| item['id'] == @mentor.id }
    assert_equal 1, row['mentees']
    assert_equal 1, row['completed_sessions']
    assert_equal 4.0, row['rating']
    assert_equal [{ 'id' => program.id, 'title' => program.title }], row['programs']
    assert row['publicly_visible']
    assert row.dig('capabilities', 'update')
    assert_equal 'private, no-store', response.headers['Cache-Control']
    assert_not_includes response.body, 'password_digest'
  end

  test 'mentor filters handle skills profile state literal search and invalid choices' do
    [{ q: 'React' }, { verification: 'verified' }, { visibility: 'published' }].each do |filters|
      get '/api/v1/admin/mentors', headers: @headers, params: filters
      assert_response :ok
      assert_equal [@mentor.id], response.parsed_body['items'].map { |row| row['id'] }
    end
    get '/api/v1/admin/mentors', headers: @headers, params: { verification: 'missing' }
    assert_equal [@missing.id], response.parsed_body['items'].map { |row| row['id'] }
    get '/api/v1/admin/mentors', headers: @headers, params: { q: '%' }
    assert_empty response.parsed_body['items']
    [{ page: 0 }, { per_page: 100 }, { sort: 'bad' }, { status: 'bad' }, { verification: 'bad' }, { visibility: 'bad' }, { direction: 'bad' }].each do |filters|
      get '/api/v1/admin/mentors', headers: @headers, params: filters
      assert_response :unprocessable_entity
    end
  end

  test 'profile editing is validated audited and rejects stale revisions without granting verification' do
    profile = @mentor.mentor_profile
    profile.update!(is_verified: false)
    version = profile.updated_at.iso8601(6)
    patch "/api/v1/admin/mentors/#{@mentor.id}", headers: @headers, params: { profile: {
      version: version, title: 'Technology Mentor', industry: 'Technology', skills: ['Python', 'Leadership'], languages: ['English'],
      mentorship_formats: ['online', 'hybrid'], is_published: true, is_verified: true
    } }, as: :json
    assert_response :ok
    assert_equal 'Technology Mentor', profile.reload.title
    assert_equal ['Leadership', 'Python'], profile.skills.order(:name).pluck(:name)
    assert_not profile.is_verified?
    assert_not response.parsed_body['publicly_visible']
    assert AdministrationAudit.exists?(action: 'mentor.profile_updated', target_id: @mentor.id)
    patch "/api/v1/admin/mentors/#{@mentor.id}", headers: @headers, params: { profile: { version: version, title: 'Stale' } }, as: :json
    assert_response :conflict
    assert_equal 'Technology Mentor', profile.reload.title
    patch "/api/v1/admin/mentors/#{@mentor.id}", headers: @headers, params: { profile: { version: profile.updated_at.iso8601(6), mentorship_formats: [] } }, as: :json
    assert_response :unprocessable_entity
    assert_equal ['online', 'hybrid'], profile.reload.mentorship_formats
    patch "/api/v1/admin/mentors/#{@mentor.id}", headers: @headers, params: { profile: { version: profile.updated_at.iso8601(6), skills: 'bad' } }, as: :json
    assert_response :unprocessable_entity
  end

  test 'missing profiles can be completed with safe defaults and management permissions are enforced' do
    patch "/api/v1/admin/mentors/#{@missing.id}", headers: @headers, params: { profile: { version: nil, title: 'Career Coach' } }, as: :json
    assert_response :ok
    profile = @missing.reload.mentor_profile
    assert_not profile.is_verified?
    assert_not profile.is_published?
    assert_not profile.accepting_bookings?
    patch "/api/v1/admin/mentors/#{@mentee.id}", headers: @headers, params: { profile: { version: nil, title: 'Wrong Role' } }, as: :json
    assert_response :not_found
    @admin.role.update!(permissions: ['users.read'])
    patch "/api/v1/admin/mentors/#{@mentor.id}", headers: @headers, params: { profile: { version: @mentor.mentor_profile.updated_at.iso8601(6), title: 'Forbidden' } }, as: :json
    assert_response :forbidden
  end

  test 'only a super admin can edit a mentor who is also an administrator' do
    @mentor.additional_roles << @admin.role
    version = @mentor.mentor_profile.updated_at.iso8601(6)
    patch "/api/v1/admin/mentors/#{@mentor.id}", headers: @headers, params: { profile: { version: version, title: 'Protected' } }, as: :json
    assert_response :forbidden
    super_admin = create_user(role: create_role('super_admin'), email: 'mentor-super@example.test')
    patch "/api/v1/admin/mentors/#{@mentor.id}", headers: auth_headers(super_admin), params: { profile: { version: version, title: 'Updated by Super Admin' } }, as: :json
    assert_response :ok
  end
  test 'pagination is stable and mentor profile photos use a platform proxy URL' do
    @mentor.mentor_profile.avatar.attach(io: File.open(Rails.root.join('test/fixtures/files/valid_avatar.png')), filename: 'mentor.png', content_type: 'image/png')
    10.times { |index| create_user(role: @mentor.role, email: "mentor-page-#{index}@example.test", full_name: "Additional Mentor #{index}") }
    get '/api/v1/admin/mentors', headers: @headers, params: { per_page: 10 }
    assert_response :ok
    assert_equal 12, response.parsed_body.dig('meta', 'total')
    first_page = response.parsed_body['items'].map { |item| item['id'] }
    assert_equal 10, first_page.size
    get '/api/v1/admin/mentors', headers: @headers, params: { per_page: 10, page: 2 }
    second_page = response.parsed_body['items'].map { |item| item['id'] }
    assert_equal 2, second_page.size
    assert_empty first_page & second_page
    get '/api/v1/admin/mentors', headers: @headers, params: { q: @mentor.email }
    assert_match %r{/rails/active_storage/blobs/proxy/}, response.parsed_body['items'].first['avatar']
  end

  test 'design analytics use real sessions assigned active mentees and exclusive verification groups' do
    @mentee.create_mentee_profile!(assigned_mentor: @mentor)
    service = create_service(mentor: @mentor)
    create_booking(service: service, mentor: @mentor, mentee: @mentee, status: 'confirmed', scheduled_at: 1.day.from_now)
    get '/api/v1/admin/mentors', headers: @headers, params: { months: 3 }
    assert_response :ok
    body = response.parsed_body
    assert_equal 1, body.dig('stats', 'active_sessions')
    assert_equal 1, body.dig('stats', 'active_mentees')
    assert_equal 1, body.dig('stats', 'pending')
    assert_nil body.dig('stats', 'rating')
    assert_equal 3, body['trend'].size
    assert_equal body.dig('stats', 'total'), body['expertise'].sum { |item| item['count'] }
    assert_equal body.dig('stats', 'total'), body['verification'].sum { |item| item['count'] }
    get '/api/v1/admin/mentors', headers: @headers, params: { tab: 'pending' }
    assert_equal [@missing.id], response.parsed_body['items'].map { |item| item['id'] }
    get '/api/v1/admin/mentors', headers: @headers, params: { months: 'invalid' }
    assert_response :unprocessable_entity
  end

  test 'program and expertise filters and sorting are applied together and choices come from records' do
    program = PlatformProgram.create!(title: 'Mentorship', status: 'active')
    program.program_mentor_assignments.create!(user: @mentor)
    skill = @mentor.mentor_profile.skills.first
    get '/api/v1/admin/mentors/options', headers: @headers
    assert_response :ok
    assert_includes response.parsed_body['skills'].map { |item| item['id'] }, skill.id
    assert_includes response.parsed_body['programs'].map { |item| item['id'] }, program.id
    %w[mentees sessions rating joined].each do |sort|
      get '/api/v1/admin/mentors', headers: @headers, params: { skill_id: skill.id, program_id: program.id, sort: sort }
      assert_response :ok
      assert_equal [@mentor.id], response.parsed_body['items'].map { |item| item['id'] }
    end
    get '/api/v1/admin/mentors', headers: @headers, params: { skill_id: 'bad' }
    assert_response :unprocessable_entity
  end

  test 'suspended status is distinct from inactive and changes remain versioned and atomic' do
    post '/api/v1/admin/mentors/bulk-status', headers: @headers, params: { mentor_ids: [@mentor.id], versions: { @mentor.id.to_s => @mentor.lock_version }, status: 'suspended' }, as: :json
    assert_response :ok
    assert_not @mentor.reload.is_active?
    assert_equal 'suspended', @mentor.mentor_profile.reload.management_status
    get '/api/v1/admin/mentors', headers: @headers, params: { tab: 'suspended' }
    assert_equal [@mentor.id], response.parsed_body['items'].map { |item| item['id'] }
    assert_equal 'suspended', response.parsed_body['items'].first['status']
    get '/api/v1/admin/mentors', headers: @headers, params: { tab: 'inactive' }
    assert_empty response.parsed_body['items']
    post '/api/v1/admin/mentors/bulk-status', headers: @headers, params: { mentor_ids: [@mentor.id, @missing.id], versions: { @mentor.id.to_s => @mentor.lock_version, @missing.id.to_s => 999 }, status: 'active' }, as: :json
    assert_response :conflict
    assert_not @mentor.reload.is_active?
    post '/api/v1/admin/mentors/bulk-status', headers: @headers, params: { mentor_ids: [@mentor.id], versions: { @mentor.id.to_s => @mentor.lock_version }, status: 'active' }, as: :json
    assert_response :ok
    assert @mentor.reload.is_active?
    assert_equal 'active', @mentor.mentor_profile.reload.management_status
  end

  test 'program assignments require active programs correct revision and both management permissions' do
    program = PlatformProgram.create!(title: 'Active Program', status: 'active')
    draft = PlatformProgram.create!(title: 'Draft Program', status: 'draft')
    patch "/api/v1/admin/mentors/#{@mentor.id}/programs", headers: @headers, params: { program_ids: [program.id], lock_version: @mentor.lock_version }, as: :json
    assert_response :no_content
    assert ProgramMentorAssignment.active.exists?(user: @mentor, platform_program: program)
    patch "/api/v1/admin/mentors/#{@mentor.id}/programs", headers: @headers, params: { program_ids: [draft.id], lock_version: @mentor.reload.lock_version }, as: :json
    assert_response :unprocessable_entity
    assert ProgramMentorAssignment.active.exists?(user: @mentor, platform_program: program)
    @admin.role.update!(permissions: %w[users.read users.update])
    patch "/api/v1/admin/mentors/#{@mentor.id}/programs", headers: @headers, params: { program_ids: [], lock_version: @mentor.lock_version }, as: :json
    assert_response :forbidden
  end

  test 'export respects selected mentors and current filters without leaking passwords' do
    get '/api/v1/admin/mentors/export', headers: @headers, params: { mentor_ids: [@mentor.id], q: 'React' }
    assert_response :ok
    rows = CSV.parse(response.body, headers: true)
    assert_equal [@mentor.id.to_s], rows.map { |row| row['id'] }
    assert_not_includes response.body, @missing.email
    assert_not_includes rows.headers, 'password'
    @admin.role.update!(permissions: ['users.read'])
    get '/api/v1/admin/mentors/export', headers: @headers
    assert_response :forbidden
  end

  test 'mentor imports validate role and preview without creating records then commit atomically' do
    file = Tempfile.new(['mentors', '.csv'])
    write_csv = ->(role) do
      file.rewind
      file.truncate(0)
      file.write(CSV.generate { |csv| csv << AdminUserImport::HEADERS; csv << ['Imported Mentor', 'import-mentor@example.test', '+256772456789', role, 'NishioHub', 'MentorPassword123!'] })
      file.flush
      Rack::Test::UploadedFile.new(file.path, 'text/csv')
    end
    assert_no_difference('User.count') do
      post '/api/v1/admin/mentors/import-preview', headers: @headers, params: { file: write_csv.call('mentee') }
      assert_response :ok
      assert_not response.parsed_body['valid']
      assert_includes response.parsed_body['rows'].first['errors'], 'Only Mentor accounts can be imported here'
      post '/api/v1/admin/mentors/import-preview', headers: @headers, params: { file: write_csv.call('mentor') }
      assert response.parsed_body['valid']
    end
    assert_difference('User.count', 1) do
      post '/api/v1/admin/mentors/import', headers: @headers, params: { file: write_csv.call('mentor') }
      assert_response :created
    end
    imported = User.find_by!(email: 'import-mentor@example.test')
    assert imported.has_role?('mentor')
    assert_nil imported.mentor_profile
    get '/api/v1/admin/mentors/import-template', headers: @headers
    assert_response :ok
    assert_equal AdminUserImport::HEADERS, CSV.parse_line(response.body)
  ensure
    file&.close!
  end

  test 'mentor contact and professional details save together with protected account fields ignored' do
    version = @mentor.mentor_profile.updated_at.iso8601(6)
    patch "/api/v1/admin/mentors/#{@mentor.id}", headers: @headers, params: { profile: { version: version, title: 'Career & Technology Mentor',
      account: { full_name: 'Updated Mentor Name', email: @mentor.email, phone_number: @mentor.phone_number, affiliation: 'Mentoring Organisation', lock_version: @mentor.lock_version, is_verified: true, role_ids: [@admin.role_id] } } }, as: :json
    assert_response :ok
    assert_equal 'Updated Mentor Name', @mentor.reload.full_name
    assert_equal 'Mentoring Organisation', @mentor.affiliation
    assert_equal 'Career & Technology Mentor', @mentor.mentor_profile.reload.title
    assert_not @mentor.has_role?('admin')
    assert_equal 'Updated Mentor Name', response.parsed_body['full_name']
  end

  test 'invalid mentor profile rolls back contact changes and stale account revisions are rejected' do
    name = @mentor.full_name
    version = @mentor.mentor_profile.updated_at.iso8601(6)
    patch "/api/v1/admin/mentors/#{@mentor.id}", headers: @headers, params: { profile: { version: version, title: '', account: { full_name: 'Should Roll Back', lock_version: @mentor.lock_version } } }, as: :json
    assert_response :unprocessable_entity
    assert_equal name, @mentor.reload.full_name
    patch "/api/v1/admin/mentors/#{@mentor.id}", headers: @headers, params: { profile: { version: version, title: 'Updated', account: { full_name: 'Stale Name', lock_version: 999 } } }, as: :json
    assert_response :conflict
    assert_equal name, @mentor.reload.full_name
  end

end
