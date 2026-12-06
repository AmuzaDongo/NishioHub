class EmailWebhookEvent < ApplicationRecord
  belongs_to :email_delivery,optional:true
  after_create_commit :enqueue
  def enqueue
    MailtrapWebhookJob.perform_later(id)
  rescue StandardError=>error
    Rails.logger.error({event:'email_webhook_enqueue_failed',webhook_id:id,error:error.class.name}.to_json)
  end
end
