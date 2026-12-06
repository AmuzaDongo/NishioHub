class EmailRemindersJob < ActiveJob::Base
  queue_as :mailers
  def perform
    # Reminders are opt-in and age-gated at send time. No private text is copied.
    Booking.where(status:'confirmed',scheduled_at:Time.current..1.hour.from_now).includes(:mentor,:mentee).find_each do |booking|
      [booking.mentor,booking.mentee].each do |user|
        EmailDelivery.record!(event:'reminder',recipient:user.email,user:user,source:booking,key:"session-reminder-#{booking.id}-#{booking.scheduled_at.to_i}-#{user.id}")
      end
    end
    EventRegistration.where(status:'registered').where.not(reminder_minutes:0).joins(:event).where(events:{status:'published',deleted_at:nil,starts_at:Time.current..1.day.from_now}).includes(:user,:event).find_each do |registration|
      event=registration.event
      next if event.starts_at>registration.reminder_minutes.minutes.from_now
      EmailDelivery.record!(event:'reminder',category:'events',recipient:registration.user.email,user:registration.user,source:registration,key:"event-reminder-#{registration.id}-#{event.starts_at.to_i}")
    end
  end
end
