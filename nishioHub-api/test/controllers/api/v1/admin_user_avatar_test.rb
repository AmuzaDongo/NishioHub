require 'test_helper'
class Api::V1::AdminUserAvatarTest < ActionDispatch::IntegrationTest
  setup do
    SystemSetting.current.update!(values: SystemSetting::DEFAULTS)
    @admin = create_user(role: create_role('admin'), email: 'photo-admin@example.test')
    @super = create_user(role: create_role('super_admin'), email: 'photo-super@example.test')
    @member = create_mentor(email: 'photo-member@example.test')
    @headers = auth_headers(@admin)
  end
  def photo
    Rack::Test::UploadedFile.new(Rails.root.join('test/fixtures/files/valid_avatar.png'), 'image/png')
  end
  def upload(user = @member, fields = {}, headers = @headers, file = photo)
    patch "/api/v1/admin/users/#{user.id}", headers: headers, params: { user: { lock_version: user.reload.lock_version }.merge(fields).to_json, avatar: file }
  end
  test 'account and picture save together and mentor views share the same image' do
    version = @member.lock_version
    auth_version = @member.auth_version
    refresh = RefreshToken.issue_for(@member)
    upload(@member, { full_name: 'Updated Mentor', is_active: true })
    assert_response :ok
    assert_equal 'Updated Mentor', @member.reload.full_name
    assert @member.avatar.attached?
    assert_equal File.binread(Rails.root.join('test/fixtures/files/valid_avatar.png')), @member.avatar.download
    assert_equal @member.avatar.blob.id, @member.mentor_profile.reload.avatar.blob.id
    assert_match %r{/rails/active_storage/blobs/proxy/}, response.parsed_body['avatar']
    assert_operator @member.lock_version, :>, version
    assert_equal auth_version, @member.auth_version
    assert_not refresh.reload.revoked?
    assert_equal true, AdministrationAudit.where(action: 'user.updated', target_id: @member.id).last.changeset['avatar_changed']
  end
  test 'the direct camera upload stores readable bytes and failed replacements preserve the image' do
    first_version = @member.lock_version
    patch "/api/v1/admin/users/#{@member.id}/avatar", headers: @headers, params: { avatar: photo, lock_version: first_version }
    assert_response :ok
    image_url = response.parsed_body['avatar']
    bytes = File.binread(Rails.root.join('test/fixtures/files/valid_avatar.png'))
    assert_equal bytes, @member.reload.avatar.download
    assert_equal bytes, @member.mentor_profile.reload.avatar.download
    blob_id = @member.avatar.blob.id
    get URI.parse(image_url).request_uri
    assert_response :ok
    assert_equal 'image/png', response.media_type
    assert_equal bytes, response.body.b
    patch "/api/v1/admin/users/#{@member.id}/avatar", headers: @headers, params: { avatar: photo, lock_version: @member.lock_version }
    assert_response :ok
    assert_not_equal blob_id, @member.reload.avatar.blob.id
    assert_equal bytes, @member.avatar.download
    current_blob = @member.avatar.blob.id
    patch "/api/v1/admin/users/#{@member.id}/avatar", headers: @headers, params: { avatar: photo, lock_version: first_version }
    assert_response :conflict
    assert_equal current_blob, @member.reload.avatar.blob.id
    bad = Rack::Test::UploadedFile.new(Rails.root.join('test/fixtures/files/notes.txt'), 'image/png')
    patch "/api/v1/admin/users/#{@member.id}/avatar", headers: @headers, params: { avatar: bad, lock_version: @member.lock_version }
    assert_response :unprocessable_entity
    assert_equal current_blob, @member.reload.avatar.blob.id
    assert_equal bytes, @member.avatar.download
  end

  test 'direct admin uploads work for legacy contacts without changing those fields' do
    @member.update_columns(phone_number: nil)
    patch "/api/v1/admin/users/#{@member.id}/avatar", headers: @headers, params: { avatar: photo, lock_version: @member.lock_version }
    assert_response :ok
    assert_nil @member.reload.phone_number
    assert_equal File.binread(Rails.root.join('test/fixtures/files/valid_avatar.png')), @member.avatar.download
    assert_equal @member.avatar.blob.id, @member.mentor_profile.reload.avatar.blob.id
  end

  test 'invalid account fields and invalid images retain the existing picture' do
    upload
    assert_response :ok
    blob_id = @member.reload.avatar.blob.id
    upload(@member, { email: 'invalid-email' })
    assert_response :unprocessable_entity
    assert_equal blob_id, @member.reload.avatar.blob.id
    assert_equal blob_id, @member.mentor_profile.reload.avatar.blob.id
    text = Rack::Test::UploadedFile.new(Rails.root.join('test/fixtures/files/notes.txt'), 'image/png')
    upload(@member, { full_name: 'Must not save' }, @headers, text)
    assert_response :unprocessable_entity
    assert_not_equal 'Must not save', @member.reload.full_name
    assert_equal blob_id, @member.avatar.blob.id
  end
  test 'stale edits cannot replace the picture or other account fields' do
    old_version = @member.lock_version
    upload
    assert_response :ok
    blob_id = @member.reload.avatar.blob.id
    upload(@member, { lock_version: old_version, full_name: 'Stale name' })
    assert_response :conflict
    assert_equal blob_id, @member.reload.avatar.blob.id
    assert_not_equal 'Stale name', @member.full_name
  end
  test 'photo changes obey account and role protections' do
    upload(@super)
    assert_response :forbidden
    upload(@admin)
    assert_response :forbidden
    upload(@admin, {}, auth_headers(@super))
    assert_response :ok
    assert @admin.reload.avatar.attached?
    @admin.role.update!(permissions: ['users.read'])
    upload
    assert_response :forbidden
    assert_not @member.reload.avatar.attached?
  end
  test 'oversized uploads and malformed multipart details are rejected' do
    file = Tempfile.new(['oversized-avatar', '.png'])
    begin
      file.binmode
      file.write(File.binread(Rails.root.join('test/fixtures/files/valid_avatar.png')))
      file.write('x' * (6.megabytes))
      file.flush
      upload(@member, {}, @headers, Rack::Test::UploadedFile.new(file.path, 'image/png'))
      assert_response :unprocessable_entity
      assert_not @member.reload.avatar.attached?
      patch "/api/v1/admin/users/#{@member.id}", headers: @headers, params: { user: '{invalid', avatar: photo }
      assert_response :unprocessable_entity
      assert_not @member.reload.avatar.attached?
    ensure
      file.close!
    end
  end
end
