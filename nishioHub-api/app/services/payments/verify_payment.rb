module Payments::VerifyPayment
  def self.call(attempt,tracking_id:nil)
    tracking_id ||= attempt.tracking_id
    raise Payments::Gateway::Unavailable,'Payment tracking is not available yet' if tracking_id.blank?
    data=Payments::Gateway.client(attempt.mode).status(tracking_id)
    order=attempt.order
    status=data['payment_status_description'].to_s.upcase
    raise Payments::Gateway::Unavailable,'Unrecognized payment status' unless %w[INVALID COMPLETED FAILED REVERSED].include?(status)
    valid=data['merchant_reference']==attempt.reference && data['currency']==order.currency && Payments::Money.minor(data['amount'],order.currency)==order.total
    raise Payments::Gateway::Unavailable,'Provider transaction does not match the expected order' unless valid
    expected={'INVALID'=>0,'COMPLETED'=>1,'FAILED'=>2,'REVERSED'=>3}
    raise Payments::Gateway::Unavailable,'Inconsistent provider payment status' unless data['status_code'].to_i==expected.fetch(status)
    order.with_lock do
      attempt.lock!
      raise Payments::Gateway::Unavailable,'Tracking identifier does not match' if attempt.tracking_id.present? && attempt.tracking_id!=tracking_id
      attempt.update!(tracking_id:tracking_id) if attempt.tracking_id.blank?
      details={reference:attempt.reference,tracking_id:attempt.tracking_id,status:status,amount:order.total,currency:order.currency}
      fingerprint=Digest::SHA256.hexdigest(details.to_json)
      Billing::GatewayEvent.find_or_create_by!(fingerprint:fingerprint){|event|event.payment_attempt=attempt;event.details=details}
      # Completed or reversed financial states cannot be downgraded by late failure notifications.
      return order if order.status=='reversed'
      if order.status=='paid' && status!='REVERSED'
        if status=='COMPLETED' && attempt.status!='completed'
          Payments::Ledger.post!(reference:"duplicate-collection-#{attempt.id}",currency:order.currency,kind:'duplicate_collection',order:order,entries:[{account:'gateway_receivable',amount:order.total},{account:'refund_payable',amount:-order.total}])
          attempt.update!(status:'completed',provider_status:status,verified_at:Time.current,error_code:'duplicate_collection_review')
          Payments::Policy.audit(nil,'payment.duplicate_collection',attempt)
        end
        return order
      end
      attempt.update!(status:status.downcase,provider_status:status,payment_method:data['payment_method'].to_s.first(50),confirmation_code:data['confirmation_code'].to_s.first(100),verified_at:Time.current,error_code:nil)
      case status
      when 'COMPLETED' then Payments::CompletePayment.call(order,attempt)
      when 'REVERSED' then Payments::CompletePayment.reverse(order,attempt)
      when 'FAILED' then Payments::Notifications.send('payment_failed',order,key:attempt.id)
      end
      Payments::Policy.audit(nil,'payment.verified',attempt,{status:status})
    end
    order
  rescue ArgumentError
    raise Payments::Gateway::Unavailable,'Invalid provider amount'
  end
end
