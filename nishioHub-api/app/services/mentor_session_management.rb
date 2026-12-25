module MentorSessionManagement
  def self.authorize!(actor, booking = nil)
    actor.reload
    unless actor.is_active? && actor.has_role?('mentor')
      raise Administration::Rejected.new('Active mentor access required', :forbidden)
    end
    raise ActiveRecord::RecordNotFound if booking && booking.mentor_id != actor.id
  end

  def self.save!(actor, data, booking: nil)
    creating = booking.nil?
    Administration.transaction do
      booking.lock! if booking
      authorize!(actor, booking)
      AdminSessionManagement.revision!(booking, data['updated_at']) if booking
      if booking && (!%w[pending confirmed].include?(booking.status) || booking.scheduled_at <= Time.current)
        raise Administration::Rejected.new('Only future pending or confirmed sessions can be rescheduled', :unprocessable_entity)
      end
      if data['mentor_id'].present? && data['mentor_id'].to_s != actor.id.to_s
        raise Administration::Rejected.new('You can only schedule your own sessions', :forbidden)
      end
      ids = AdminProgramManagement.ids!(data['mentee_ids'])
      User.where(id: ids + [actor.id]).order(:id).lock.load
      authorize!(actor, booking)
      connected = MentorMenteeQuery.new(actor).base.where(users: { id: ids }).count
      if connected != ids.size
        raise Administration::Rejected.new('Choose mentees assigned to you or connected through your sessions', :unprocessable_entity)
      end
      if data['program_id'].present? && !(booking && booking.platform_program_id.to_s == data['program_id'].to_s) &&
          !ProgramMentorAssignment.active.exists?(user_id: actor.id, platform_program_id: data['program_id'])
        raise Administration::Rejected.new('Choose a program you mentor', :forbidden)
      end
      # Share scheduling validation, not administrator permissions.
      valid = AdminSessionManagement.validate!(data.merge('mentor_id' => actor.id), booking: booking)
      attrs = valid[:attrs].merge(objectives: data.fetch('objectives', booking&.objectives || []), session_tags: data.fetch('tags', booking&.session_tags || []))
      if booking
        if booking.total_price.positive? && (booking.mentee_id != ids.first || booking.booking_participants.pluck(:user_id).sort != ids.sort)
          raise Administration::Rejected.new('Keep the original attendees for a paid booking', :unprocessable_entity)
        end
        booking.update!(attrs)
      else
        # Mentor-arranged sessions are explicitly complimentary. Paid services use checkout.
        service = Service.create!(mentor: actor, category: valid[:category], title: data['title'], description: data['description'].presence || 'Mentor-arranged session', duration: attrs[:duration], price: 0, is_active: false, tags: [])
        booking = Booking.create!(attrs.merge(service: service, total_price: 0, status: 'confirmed', payment_status: 'pending', skip_participant_notifications: true))
      end
      booking.booking_participants.where.not(user_id: ids).destroy_all
      ids.each { |id| booking.booking_participants.find_or_create_by!(user_id: id) }
      booking.skip_participant_notifications = false
      booking.touch
      NotifyBookingParticipants.call(booking, revision: creating ? nil : booking.updated_at.iso8601(6))
      notify_group_emails!(booking)
      Administration.audit!(actor, 'mentor.session_saved', booking, { participant_ids: ids, created: creating })
      booking.reload
    end
  end

  def self.status!(actor, booking, value, version)
    Administration.transaction do
      booking.lock!; authorize!(actor, booking); AdminSessionManagement.revision!(booking, version)
      allowed = booking.status == 'pending' ? %w[confirmed cancelled] : booking.status == 'confirmed' ? %w[completed cancelled] : []
      raise Administration::Rejected.new('This session cannot move to that status', :unprocessable_entity) unless allowed.include?(value)
      if value.in?(%w[confirmed completed]) && booking.total_price.positive? && booking.payment_status != 'completed'
        raise Administration::Rejected.new('Verified payment is required before confirming or completing a paid session', :payment_required)
      end
      if value == 'confirmed'
        raise Administration::Rejected.new('Confirm the request before its start time', :unprocessable_entity) if booking.scheduled_at <= Time.current
        ids = booking.booking_participants.pluck(:user_id) | [booking.mentee_id]
        User.where(id: ids + [actor.id]).order(:id).lock.load
        if BookingSchedule.conflict?(mentor_id: actor.id, mentee_ids: ids, starts_at: booking.scheduled_at, duration: booking.duration, except_id: booking.id)
          raise Administration::Rejected.new('A mentor or attendee already has a session at this time', :unprocessable_entity)
        end
      end
      if value == 'completed' && booking.scheduled_at + booking.duration.minutes > Time.current
        raise Administration::Rejected.new('Complete the session after its scheduled end', :unprocessable_entity)
      end
      booking.update!(status: value)
      notify_group_emails!(booking)
      Administration.audit!(actor, 'mentor.session_status_updated', booking, { status: value })
      booking
    end
  end

  def self.attendance!(actor, booking, participant_id, value, version)
    Administration.transaction do
      booking.lock!; authorize!(actor, booking); AdminSessionManagement.revision!(booking, version)
      unless [true, false, nil].include?(value) && %w[confirmed completed].include?(booking.status) && booking.scheduled_at <= Time.current
        raise Administration::Rejected.new('Record attendance after a confirmed session starts', :unprocessable_entity)
      end
      person = booking.booking_participants.find(participant_id)
      person.update!(attended: value, recorded_at: value.nil? ? nil : Time.current)
      booking.touch
      Administration.audit!(actor, 'mentor.session_attendance_updated', booking, { user_id: person.user_id, attended: value })
    end
  end

  def self.notify_group_emails!(booking)
    User.where(id: booking.booking_participants.select(:user_id), is_active: true).where.not(id: [booking.mentee_id, booking.mentor_id]).find_each do |recipient|
      EmailDelivery.record!(event: 'session_updated', recipient: recipient.email, user: recipient, source: booking,
        key: "session-#{booking.id}-#{booking.updated_at.to_f}-#{recipient.id}")
    end
  end

end
