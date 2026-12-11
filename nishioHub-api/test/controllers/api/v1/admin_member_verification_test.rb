require 'test_helper'
class Api::V1::AdminMemberVerificationTest < ActionDispatch::IntegrationTest
  setup do
    SystemSetting.current.update!(values: SystemSetting::DEFAULTS)
    @admin = create_user(role: create_role('admin'), email: 'verify-admin@example.test')
    @mentor = create_mentor
    @mentor.mentor_profile.update!(is_verified: false)
    @mentee = create_mentee
    @mentee.update!(is_verified: false)
    @headers = auth_headers(@admin)
  end
  def payload(user, **changes)
    { verified: true, reviewed: true, reason: 'Reviewed the supporting verification evidence.', lock_version: user.reload.lock_version,
      profile_version: user.mentor_profile&.updated_at&.iso8601(6) }.merge(changes)
  end
  test 'mentor verification persists to its profile updates discovery and leaves email verification separate' do
    email_state = @mentor.is_verified?
    patch "/api/v1/admin/mentors/#{@mentor.id}/verification", headers: @headers, params: { verification: payload(@mentor) }, as: :json
    assert_response :ok
    assert @mentor.mentor_profile.reload.is_verified?
    assert_equal email_state, @mentor.reload.is_verified?
    assert response.parsed_body.dig('profile', 'is_verified')
    assert response.parsed_body['publicly_visible']
    audit = AdministrationAudit.find_by!(action: 'mentor.verification_approved', target_id: @mentor.id)
    assert_equal @admin.id, audit.actor_id
    assert_equal 'mentor_profile', audit.changeset['verification_kind']
    get "/api/v1/admin/mentors/#{@mentor.id}", headers: @headers
    assert response.parsed_body.dig('mentor', 'profile', 'is_verified')
  end
  test 'mentee email verification persists and appears in both management list and details' do
    patch "/api/v1/admin/mentees/#{@mentee.id}/verification", headers: @headers, params: { verification: payload(@mentee) }, as: :json
    assert_response :ok
    assert @mentee.reload.is_verified?
    assert response.parsed_body['is_verified']
    assert AdministrationAudit.exists?(action: 'mentee.verification_approved', target_id: @mentee.id)
    get "/api/v1/admin/mentees/#{@mentee.id}/details", headers: @headers
    assert_response :ok
    assert response.parsed_body.dig('mentee', 'is_verified')
    get '/api/v1/admin/mentees', headers: @headers
    assert response.parsed_body['mentees'].find { |row| row['id'] == @mentee.id }['is_verified']
  end
  test 'verification requires admin permission a real review note and current revisions' do
    path = "/api/v1/admin/mentors/#{@mentor.id}/verification"
    patch path, params: { verification: payload(@mentor) }, as: :json
    assert_response :unauthorized
    patch path, headers: auth_headers(@mentee), params: { verification: payload(@mentor) }, as: :json
    assert_response :forbidden
    [{ reviewed: false }, { reason: 'short' }, { verified: 'true' }, { profile_version: 'stale' }, { lock_version: 999 }].each do |changes|
      patch path, headers: @headers, params: { verification: payload(@mentor, **changes) }, as: :json
      assert_response changes.key?(:profile_version) || changes.key?(:lock_version) ? :conflict : :unprocessable_entity
      assert_not @mentor.mentor_profile.reload.is_verified?
    end
    @admin.role.update!(permissions: ['users.read'])
    patch path, headers: @headers, params: { verification: payload(@mentor) }, as: :json
    assert_response :forbidden
  end
  test 'mentor application decisions cannot be bypassed with manual verification' do
    application = @mentor.create_mentor_application!(status: 'submitted')
    %w[submitted changes_requested rejected].each do |status|
      application.update!(status: status)
      patch "/api/v1/admin/mentors/#{@mentor.id}/verification", headers: @headers, params: { verification: payload(@mentor) }, as: :json
      assert_response :unprocessable_entity
      assert_not @mentor.mentor_profile.reload.is_verified?
    end
  end
  test 'wrong role missing profile inactive mentor and protected accounts are rejected' do
    patch "/api/v1/admin/mentors/#{@mentee.id}/verification", headers: @headers, params: { verification: payload(@mentee) }, as: :json
    assert_response :not_found
    missing = create_user(role: @mentor.role, email: 'verify-missing@example.test')
    patch "/api/v1/admin/mentors/#{missing.id}/verification", headers: @headers, params: { verification: payload(missing) }, as: :json
    assert_response :unprocessable_entity
    @mentor.update!(is_active: false)
    patch "/api/v1/admin/mentors/#{@mentor.id}/verification", headers: @headers, params: { verification: payload(@mentor) }, as: :json
    assert_response :unprocessable_entity
    @mentor.update!(is_active: true)
    @mentor.additional_roles << @admin.role
    patch "/api/v1/admin/mentors/#{@mentor.id}/verification", headers: @headers, params: { verification: payload(@mentor) }, as: :json
    assert_response :forbidden
    super_admin = create_user(role: create_role('super_admin'), email: 'verify-super@example.test')
    patch "/api/v1/admin/mentors/#{@mentor.id}/verification", headers: auth_headers(super_admin), params: { verification: payload(@mentor) }, as: :json
    assert_response :ok
  end
end
