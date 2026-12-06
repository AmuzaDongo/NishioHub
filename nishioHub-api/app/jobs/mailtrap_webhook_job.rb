class MailtrapWebhookJob < ActiveJob::Base
  queue_as :mailers
  retry_on ActiveRecord::Deadlocked,wait:5.seconds,attempts:3
  def perform(id)
    record=EmailWebhookEvent.find_by(id:id)
    return unless record
    record.with_lock do
      return if record.processed_at
      delivery=record.email_delivery
      if delivery
        delivery.with_lock { MailtrapEventProcessor.apply(delivery,record) }
      end
      record.update!(processed_at:Time.current)
    end
  end
end
