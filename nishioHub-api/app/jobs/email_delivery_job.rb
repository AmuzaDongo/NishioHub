class EmailDeliveryJob < ActiveJob::Base
  queue_as :mailers
  retry_on Net::SMTPServerBusy,Net::OpenTimeout,SocketError,wait: ->(attempt) { [30 * (2 ** attempt), 3600].min },attempts:5 do |job,error|
    EmailDelivery.where(id:job.arguments.first,status:'deferred').update_all(status:'failed',failed_at:Time.current,error_message:error.class.name,updated_at:Time.current)
  end
  def perform(id)
    delivery=EmailDelivery.find_by(id:id);return unless delivery
    delivery.with_lock do
      return if delivery.sent_at
      return if %w[sent delivered bounced complained suppressed uncertain sending].include?(delivery.status)
      if delivery.attempts>=5
        delivery.update!(status:'failed',failed_at:Time.current,error_message:'AttemptLimitReached');return
      end
      unless delivery.permitted?
        delivery.update!(status:'suppressed');return
      end
      if MailIdentity.paused?
        delivery.update!(status:'pending',error_message:'MailtrapPaused');return
      end
      raise Net::SMTPServerBusy,'Mailtrap is not configured' unless MailIdentity.configured?
      delivery.update!(status:'sending',attempts:delivery.attempts+1,error_message:nil)
    end
    # No DB lock is held during network I/O. A crash/ambiguous SMTP timeout is never blindly retried.
    CommunicationMailer.with(delivery_id:id).transactional.deliver_now
    smtp_accepted=true
    delivery.update!(sent_at:Time.current)
    EmailDelivery.where(id:id,status:'sending').update_all(status:'sent')
    Rails.logger.info({event:'email_accepted',delivery_id:id}.to_json)
  rescue Net::SMTPServerBusy,Net::OpenTimeout,SocketError=>error
    record_failure(delivery,'deferred',error);raise
  rescue Net::ReadTimeout,IOError,SystemCallError=>error
    record_failure(delivery,'uncertain',error)
  rescue StandardError=>error
    state=smtp_accepted ? 'uncertain' : 'failed'
    record_failure(delivery,state,error)
    Rails.logger.error({event:'email_failed',delivery_id:id,error:error.class.name}.to_json)
  end
  private
  def record_failure(delivery,state,error)
    return unless delivery
    changes={status:state,error_message:error.class.name,updated_at:Time.current}
    changes[:failed_at]=Time.current unless state=='deferred'
    EmailDelivery.where(id:delivery.id,status:%w[pending queued sending deferred]).update_all(changes)
  end
end
