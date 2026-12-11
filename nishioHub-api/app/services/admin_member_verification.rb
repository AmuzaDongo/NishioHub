# Explicit administrative verification, separate from ordinary profile edits.
module AdminMemberVerification
  def self.call(actor, user, source, kind:)
    Administration.transaction do
      actor.reload
      Administration.authorize!(actor, 'users.read')
      Administration.authorize!(actor, 'users.update')
      user.lock!
      Administration.manage_user!(actor, user)
      AdminUserManagement.revision!(user, source[:lock_version])
      verified = source[:verified]
      unless [true, false].include?(verified) && source[:reviewed] == true
        raise Administration::Rejected.new('Confirm that you reviewed the verification evidence and choose a valid verification state.', :unprocessable_entity)
      end
      reason = source[:reason].to_s.strip
      unless reason.length.between?(10, 1000)
        raise Administration::Rejected.new('Provide a verification note between 10 and 1,000 characters.', :unprocessable_entity)
      end
      if kind == 'mentor'
        profile = user.mentor_profile
        raise Administration::Rejected.new('Complete the mentor profile before verifying it.', :unprocessable_entity) unless profile
        profile.lock!
        unless source[:profile_version] == profile.updated_at.iso8601(6)
          raise Administration::Rejected.new('This mentor profile changed. Reload before verifying.', :conflict)
        end
        application = user.mentor_application
        if verified && application && %w[submitted changes_requested rejected].include?(application.status)
          raise Administration::Rejected.new('This mentor has an application awaiting review or correction. Open Review Application and approve a complete submitted application there.', :unprocessable_entity)
        end
        raise Administration::Rejected.new('Activate the mentor account before verifying its profile.', :unprocessable_entity) if verified && !user.is_active?
        profile.update!(is_verified: verified)
        profile.touch
        user.touch
      else
        # User.is_verified records email verification; it is not a background check.
        user.update!(is_verified: verified)
        user.touch
      end
      Administration.audit!(actor, "#{kind}.verification_#{verified ? 'approved' : 'revoked'}", user,
        { verified: verified, reason: reason, verification_kind: kind == 'mentor' ? 'mentor_profile' : 'email' })
    end
    user
  end
end
