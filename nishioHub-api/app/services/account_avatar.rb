# Uploads replace only attachment records, so legacy contact validation cannot
# prevent an authenticated user from changing their photo.
module AccountAvatar
  TYPES = %w[image/jpeg image/png image/webp].freeze
  def self.replace!(user, file, actor:)
    unless file.is_a?(ActionDispatch::Http::UploadedFile) && file.size.positive? && file.size <= 5.megabytes && TYPES.include?(Marcel::MimeType.for(file.tempfile))
      raise Administration::Rejected.new('Choose a JPEG, PNG or WebP image up to 5 MB.', :unprocessable_entity)
    end
    user.with_lock do
      blob = ActiveStorage::Blob.create_and_upload!(io: file.tempfile, filename: file.original_filename, content_type: Marcel::MimeType.for(file.tempfile))
      user.create_avatar_attachment!(name: 'avatar', blob: blob)
      if (profile = user.mentor_profile)
        profile.with_lock { profile.create_avatar_attachment!(name: 'avatar', blob: blob) }
      end
      user.touch
      Administration.audit!(actor, 'user.avatar_updated', user, { avatar_changed: true })
    end
    user.reload
  end
end
