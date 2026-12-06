class FinanceMaintenanceJob < ApplicationJob
  def perform
    Billing::PaymentAttempt.where(status:%w[pending uncertain completed]).where.not(tracking_id:nil).where('verified_at IS NULL OR verified_at < ?',1.hour.ago).limit(100).find_each{|attempt|PaymentVerificationJob.perform_later(attempt.id)}
    Billing::Subscription.where(cancelled_at:nil).where(ends_at:Time.current..3.days.from_now).find_each do |subscription|
      Payments::Notifications.send('subscription_renewal',subscription.order,key:subscription.id)
    end
    Billing::Subscription.where(cancelled_at:nil).where('ends_at < ?',Time.current).find_each do |subscription|
      Payments::Notifications.send('subscription_expired',subscription.order,key:subscription.id)
    end
    Billing::Earning.where(status:'pending').where.not(settled_at:nil).find_each do |earning|
      booking=earning.order.source
      next unless booking.is_a?(Booking)&&booking.status=='completed'&&booking.scheduled_at+booking.duration.minutes+Payments::Policy.config.fetch('dispute_days',7).days<=Time.current
      earning.update!(status:'available',available_at:Time.current)
    end
  end
end
