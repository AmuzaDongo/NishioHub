module MailtrapEventProcessor
  STATES={'delivery'=>'delivered','bounce'=>'bounced','soft_bounce'=>'deferred','soft bounce'=>'deferred','spam_complaint'=>'complained','spam'=>'complained','reject'=>'failed','suspension'=>'suppressed','unsubscribe'=>'suppressed'}.freeze
  def self.call(event)
    return unless STATES.key?(event['event']) && event['event_id'].is_a?(String) && event['event_id'].length.between?(1,200)
    return unless event['sending_domain_name']=='nishiohub.com' && event['sending_stream']=='transactional'
    message_id=event['message_id'].to_s.delete_prefix('<').delete_suffix('>')
    return unless message_id.present? && message_id.length<=200
    variables=event['custom_variables'];delivery=nil
    if variables.is_a?(Hash) && variables['delivery_id'].to_s.match?(/\A[1-9]\d*\z/)
      candidate=EmailDelivery.find_by(id:variables['delivery_id'])
      reference=variables['delivery_reference'].to_s
      if candidate && reference.match?(/\A[0-9a-f]{64}\z/) && ActiveSupport::SecurityUtils.secure_compare(candidate.correlation_reference,reference)
        delivery=candidate if candidate.recipient_email==event['email'].to_s.downcase
      end
    end
    delivery ||= EmailDelivery.find_by(provider_message_id:message_id,recipient_email:event['email'].to_s.downcase)
    return unless delivery && delivery.attempts.positive?
    occurred=Time.at(Float(event.fetch('timestamp'))).utc
    return if occurred>5.minutes.from_now || occurred<90.days.ago
    EmailWebhookEvent.create_or_find_by!(event_id:event['event_id']) do |record|
      record.assign_attributes(email_delivery:delivery,event_type:event['event'],provider_message_id:message_id,occurred_at:occurred,created_at:Time.current)
    end
  rescue ArgumentError,TypeError,KeyError
    nil # Ignore malformed individual events without discarding valid events in the batch.
  end
  def self.apply(delivery,record)
    status=STATES.fetch(record.event_type);occurred=record.occurred_at
    return if delivery.status=='complained'
    return if delivery.last_event_at && occurred<delivery.last_event_at && !%w[bounced complained suppressed].include?(status)
    return if %w[bounced suppressed].include?(delivery.status) && !%w[bounced complained suppressed].include?(status)
    return if delivery.provider_message_id.present? && delivery.provider_message_id!=record.provider_message_id
    changes={provider_message_id:record.provider_message_id,status:status,last_event_at:[delivery.last_event_at,occurred].compact.max}
    changes[:error_message]='ProviderUnsubscribe' if record.event_type=='unsubscribe'
    changes[:delivered_at]=occurred if status=='delivered'
    changes[:failed_at]=occurred if %w[bounced failed complained].include?(status)
    delivery.update!(changes)
  end
end
