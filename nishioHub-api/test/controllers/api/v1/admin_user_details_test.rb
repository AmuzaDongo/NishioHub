require 'test_helper'
class Api::V1::AdminUserDetailsTest < ActionDispatch::IntegrationTest
  setup do
    SystemSetting.current.update!(values: SystemSetting::DEFAULTS)
    @admin = create_user(role: create_role('admin'), email: 'user-details-admin@example.test')
    @mentor = create_mentor(email: 'user-details-mentor@example.test')
    @mentee = create_mentee(email: 'user-details-mentee@example.test')
    @headers = auth_headers(@admin)
  end

  test 'details work for all account roles and preserve protected account capabilities' do
    super_admin = create_user(role: create_role('super_admin'), email: 'user-details-super@example.test')
    school = create_user(role: create_role('school'), email: 'school-details@example.test')
    organization = create_user(role: create_role('organization'), email: 'organization-details@example.test')
    unassigned = create_user(email: 'unassigned-details@example.test')
    [@mentor, @mentee, @admin, super_admin, school, organization, unassigned].each do |user|
      get "/api/v1/admin/users/#{user.id}", headers: @headers
      assert_response :ok
      body = response.parsed_body
      assert_equal user.id, body.dig('user', 'id')
      assert_equal user.effective_roles.size, body.dig('stats', 'roles')
      assert_equal 0, body.dig('history_meta', 'total')
      assert_equal 'no-store', response.headers['Cache-Control']
      assert_not_includes response.body, 'hashed_password'
      assert_not body.dig('user', 'capabilities', 'update') if user.platform_admin?
    end
    get "/api/v1/admin/users/#{@admin.id}", headers: auth_headers(super_admin)
    assert_response :ok
    assert response.parsed_body.dig('user', 'capabilities', 'update')
  end

  test 'participation counts use persisted memberships bookings and unexpired sign ins without duplicates' do
    @mentor.additional_roles << @mentee.role
    program = PlatformProgram.create!(title: 'Combined Mentorship')
    program.program_memberships.create!(user: @mentor)
    program.program_mentor_assignments.create!(user: @mentor)
    archived_assignment = PlatformProgram.create!(title: 'Past program')
    archived_assignment.program_memberships.create!(user: @mentor, is_active: false)
    service = create_service(mentor: @mentor)
    create_booking(service: service, mentor: @mentor, mentee: @mentee, status: 'completed')
    create_booking(service: service, mentor: @mentor, mentee: @mentee, status: 'pending')
    RefreshToken.create!(user: @mentor, token: 'active-secret', expires_at: 1.day.from_now, revoked: false)
    RefreshToken.create!(user: @mentor, token: 'expired-secret', expires_at: 1.day.ago, revoked: false)
    RefreshToken.create!(user: @mentor, token: 'revoked-secret', expires_at: 1.day.from_now, revoked: true)
    get "/api/v1/admin/users/#{@mentor.id}", headers: @headers
    assert_response :ok
    body = response.parsed_body
    assert_equal({ 'roles' => 2, 'programs' => 1, 'completed_sessions' => 1, 'active_sign_ins' => 1 }, body['stats'])
    assert_equal [program.id], body['programs'].map { |item| item['id'] }
    assert_equal 'Austin, US', body.dig('profile', 'location')
    assert_equal 'Mentor bio', body.dig('profile', 'bio')
    %w[active-secret expired-secret revoked-secret birth_date address].each { |secret| assert_not_includes response.body, secret }
  end

  test 'activity is scoped paginated searchable and never includes raw audit payloads' do
    23.times do |index|
      Administration.audit!(@admin, index.zero? ? 'user.password_reset' : 'user.updated', @mentor, { secret: 'never-expose-this-value' })
    end
    Administration.audit!(@admin, 'unrelated.user', @mentee, {})
    get "/api/v1/admin/users/#{@mentor.id}", headers: @headers
    assert_response :ok
    body = response.parsed_body
    assert_equal 20, body['history'].size
    assert_equal 23, body.dig('history_meta', 'total')
    assert_equal 2, body.dig('history_meta', 'total_pages')
    assert_not_includes response.body, 'never-expose-this-value'
    assert_not_includes response.body, 'changeset'
    get "/api/v1/admin/users/#{@mentor.id}", headers: @headers, params: { activity_page: 2 }
    assert_equal 3, response.parsed_body['history'].size
    get "/api/v1/admin/users/#{@mentor.id}", headers: @headers, params: { activity_q: 'password_reset' }
    assert_equal 1, response.parsed_body.dig('history_meta', 'total')
    get "/api/v1/admin/users/#{@mentor.id}", headers: @headers, params: { activity_q: '%' }
    assert_empty response.parsed_body['history']
    [0, -1, 'invalid'].each do |page|
      get "/api/v1/admin/users/#{@mentor.id}", headers: @headers, params: { activity_page: page }
      assert_response :unprocessable_entity
    end
  end

  test 'read and role permissions are enforced and missing accounts return not found' do
    get "/api/v1/admin/users/#{@mentor.id}"
    assert_response :unauthorized
    get "/api/v1/admin/users/#{@admin.id}", headers: auth_headers(@mentee)
    assert_response :forbidden
    @admin.role.update!(permissions: ['users.read'])
    get "/api/v1/admin/users/#{@mentor.id}", headers: @headers
    assert_response :ok
    assert_nil response.parsed_body['access']
    assert_not response.parsed_body.dig('user', 'capabilities', 'update')
    get '/api/v1/admin/users/999999999', headers: @headers
    assert_response :not_found
    @admin.role.update!(permissions: [])
    get "/api/v1/admin/users/#{@mentor.id}", headers: @headers
    assert_response :forbidden
  end
end
