require 'test_helper'
class Api::V1::AdminRolesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @admin = create_user(role: create_role('admin'), email: 'roles-admin@example.test')
    @super = create_user(role: create_role('super_admin'), email: 'roles-super@example.test')
  end

  test 'description edits and equivalent grants keep sessions active while changes revoke primary and additional assignments' do
    member = create_user(role: create_role('mentee'), email: 'role-session-member@example.test')
    extra = Role.create!(name: 'support_bundle', permissions: ['users.read'])
    member.additional_roles << extra
    refresh = RefreshToken.issue_for(member)
    patch "/api/v1/admin/roles/#{extra.id}", headers: auth_headers(@super), params: { role: { description: 'Support learners', lock_version: extra.lock_version } }, as: :json
    assert_response :ok
    assert_not refresh.reload.revoked?
    patch "/api/v1/admin/roles/#{extra.id}", headers: auth_headers(@super), params: { role: { permissions: ['users.read', 'users.read'], lock_version: extra.reload.lock_version } }, as: :json
    assert_response :ok
    assert_equal ['users.read'], extra.reload.permissions
    assert_not refresh.reload.revoked?
    patch "/api/v1/admin/roles/#{extra.id}", headers: auth_headers(@super), params: { role: { permissions: [], lock_version: extra.lock_version } }, as: :json
    assert_response :ok
    assert refresh.reload.revoked?

    admin_refresh = RefreshToken.issue_for(@admin)
    grants = @admin.role.effective_permissions.reverse
    patch "/api/v1/admin/roles/#{@admin.role_id}", headers: auth_headers(@super), params: { role: { permissions: grants, lock_version: @admin.role.lock_version } }, as: :json
    assert_response :ok
    assert_not admin_refresh.reload.revoked?
  end

  test 'custom roles cannot be renamed into reserved built in aliases and stale updates are rejected' do
    role = Role.create!(name: 'custom_support', permissions: ['users.read'])
    %w[mentor men_tor super_admin].each do |name|
      patch "/api/v1/admin/roles/#{role.id}", headers: auth_headers(@super), params: { role: { name: name, lock_version: role.lock_version } }, as: :json
      assert_response :unprocessable_entity
      assert_equal 'custom_support', role.reload.name
    end
    old_version = role.lock_version
    role.update!(description: 'Changed elsewhere')
    patch "/api/v1/admin/roles/#{role.id}", headers: auth_headers(@super), params: { role: { description: 'Overwrite', lock_version: old_version } }, as: :json
    assert_response :conflict
    assert_equal 'Changed elsewhere', role.reload.description
  end

  test 'member roles allow description changes but not administration grants and malformed grants fail' do
    role = create_role('mentor')
    patch "/api/v1/admin/roles/#{role.id}", headers: auth_headers(@super), params: { role: { description: 'Guide and support learners', lock_version: role.lock_version } }, as: :json
    assert_response :ok
    assert_equal 'Guide and support learners', role.reload.description
    patch "/api/v1/admin/roles/#{role.id}", headers: auth_headers(@super), params: { role: { permissions: ['users.read'], lock_version: role.lock_version } }, as: :json
    assert_response :unprocessable_entity
    post '/api/v1/admin/roles', headers: auth_headers(@super), params: { role: { name: 'invalid_grants', permissions: 'users.read' } }, as: :json
    assert_response :unprocessable_entity
    assert_not Role.exists?(name: 'invalid_grants')
  end

  test 'managers can retain existing grants but cannot add grants outside their own access' do
    role = Role.create!(name: 'finance_assistant', permissions: ['finance.read'])
    @admin.role.update!(permissions: %w[roles.read roles.manage users.read])
    patch "/api/v1/admin/roles/#{role.id}", headers: auth_headers(@admin), params: { role: { permissions: ['finance.read', 'users.read'], lock_version: role.lock_version } }, as: :json
    assert_response :ok
    assert_equal ['finance.read', 'users.read'], role.reload.permissions
    patch "/api/v1/admin/roles/#{role.id}", headers: auth_headers(@admin), params: { role: { permissions: ['finance.read', 'users.read', 'finance.gateway'], lock_version: role.lock_version } }, as: :json
    assert_response :forbidden
    assert_not_includes role.reload.permissions, 'finance.gateway'
  end

  test 'saving changes to a role assigned to the actor reports session revocation' do
    role = Role.create!(name: 'my_support_bundle', permissions: ['users.read'])
    @admin.additional_roles << role
    refresh = RefreshToken.issue_for(@admin)
    old_headers = auth_headers(@admin)
    patch "/api/v1/admin/roles/#{role.id}", headers: old_headers, params: { role: { description: 'Description only', lock_version: role.lock_version } }, as: :json
    assert_response :ok
    assert_equal false, response.parsed_body['actor_session_revoked']
    patch "/api/v1/admin/roles/#{role.id}", headers: old_headers, params: { role: { permissions: ['users.read', 'users.export'], lock_version: role.reload.lock_version } }, as: :json
    assert_response :ok
    assert_equal true, response.parsed_body['actor_session_revoked']
    assert refresh.reload.revoked?
    get '/api/v1/admin/roles', headers: old_headers
    assert_response :unauthorized
  end

  test 'custom roles validate and persist permissions with audit records' do
    post '/api/v1/admin/roles', headers: auth_headers(@admin), params: { role: { name: 'account_support', description: 'Support users', permissions: ['users.read'] } }, as: :json
    assert_response :created
    role = Role.find(response.parsed_body['id'])
    assert_equal ['users.read'], role.permissions
    patch "/api/v1/admin/roles/#{role.id}", headers: auth_headers(@admin), params: { role: { description: 'Updated support', permissions: ['users.read', 'users.export'], lock_version: role.lock_version } }, as: :json
    assert_response :ok
    assert_equal 'Updated support', role.reload.description
    assert AdministrationAudit.exists?(target_id: role.id, action: 'role.updated')
    delete "/api/v1/admin/roles/#{role.id}", headers: auth_headers(@admin), params: { lock_version: role.lock_version }, as: :json
    assert_response :no_content
  end

  test 'built in roles are protected through new and legacy endpoints' do
    patch "/api/v1/admin/roles/#{@admin.role_id}", headers: auth_headers(@admin), params: { role: { permissions: [], lock_version: @admin.role.lock_version } }, as: :json
    assert_response :forbidden
    patch "/api/v1/roles/#{@super.role_id}", headers: auth_headers(@admin), params: { name: 'renamed' }, as: :json
    assert_response :forbidden
    delete "/api/v1/roles/#{@admin.role_id}", headers: auth_headers(@admin)
    assert_response :unprocessable_entity
    post '/api/v1/roles', headers: auth_headers(@admin), params: { name: 'superadmin' }, as: :json
    assert_response :unprocessable_entity
    assert_equal 'super_admin', @super.role.reload.name
  end

  test 'assigned custom roles cannot be deleted and unknown grants cannot be saved' do
    role = Role.create!(name: 'assigned_support', permissions: ['users.read'])
    @admin.additional_roles << role
    delete "/api/v1/admin/roles/#{role.id}", headers: auth_headers(@super), params: { lock_version: role.lock_version }, as: :json
    assert_response :unprocessable_entity
    patch "/api/v1/admin/roles/#{role.id}", headers: auth_headers(@super), params: { role: { permissions: ['unknown.grant'], lock_version: role.lock_version } }, as: :json
    assert_response :unprocessable_entity
    assert_equal ['users.read'], role.reload.permissions
  end

  test 'only super admin can change admin grants and changes revoke existing sessions' do
    token = auth_headers(@admin)
    refresh = RefreshToken.issue_for(@admin)
    patch "/api/v1/admin/roles/#{@admin.role_id}", headers: auth_headers(@super), params: { role: { permissions: ['users.read', 'roles.read'], lock_version: @admin.role.lock_version } }, as: :json
    assert_response :ok
    assert refresh.reload.revoked
    get '/api/v1/admin/users', headers: token
    assert_response :unauthorized
    get '/api/v1/admin/users', headers: auth_headers(@admin.reload)
    assert_response :ok
    post '/api/v1/admin/users', headers: auth_headers(@admin), params: { user: {} }, as: :json
    assert_response :forbidden
  end

  test 'role managers cannot grant permissions they do not hold' do
    @admin.role.update!(permissions: ['roles.read', 'roles.manage'])
    post '/api/v1/admin/roles', headers: auth_headers(@admin), params: { role: { name: 'grant_escalation', permissions: ['users.create'] } }, as: :json
    assert_response :forbidden
    assert_not Role.exists?(name: 'grant_escalation')
  end
end
