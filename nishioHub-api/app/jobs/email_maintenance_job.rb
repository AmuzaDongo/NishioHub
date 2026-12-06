class EmailMaintenanceJob < ActiveJob::Base
  queue_as :mailers
  def perform
    unless MailIdentity.paused?
      EmailDelivery.where(status:'pending',error_message:'MailtrapPaused').find_each(&:enqueue)
    end
    EmailDelivery.where(status:%w[pending queued],updated_at:..10.minutes.ago).find_each(&:enqueue)
    EmailDelivery.where(status:'sending',updated_at:..15.minutes.ago).update_all(status:'uncertain',error_message:'WorkerInterrupted',failed_at:Time.current)
    EmailWebhookEvent.where(processed_at:nil,created_at:..5.minutes.ago).find_each(&:enqueue)
    EmailRequestLimit.where(created_at:..2.days.ago).delete_all
    EmailWebhookEvent.where(created_at:..90.days.ago).where.not(processed_at:nil).delete_all
    EmailDelivery.where(created_at:..90.days.ago).where.not(status:%w[pending queued sending deferred]).delete_all
  end
end
