module Payments::InitiatePayment
  def self.call(order,actor)
    Payments::Policy.payer!(actor,order.beneficiary)
    raise Administration::Rejected,'Only the payer can start checkout' unless order.payer_id==actor.id
    attempt=nil
    order.with_lock do
      raise Administration::Rejected.new('Order is not awaiting payment',:unprocessable_entity) unless order.status=='pending' && order.total.positive? && order.expires_at>Time.current
      if order.source.is_a?(Booking) && (!order.source.status.in?(%w[pending confirmed]) || order.source.scheduled_at<=Time.current)
        raise Administration::Rejected.new('This booking is no longer payable',:unprocessable_entity)
      end
      attempt=order.payment_attempts.where(status:%w[created submitting pending uncertain]).first
      return attempt if attempt&.checkout_url.present?
      raise Payments::Gateway::Uncertain,'An existing payment attempt needs reconciliation before retrying' if attempt
      Payments::Pesapal::Configuration.credentials
      raise Payments::Gateway::Unavailable,'Configure the registered Pesapal IPN ID' if ENV['PESAPAL_IPN_ID'].blank?
      attempt=order.payment_attempts.create!(reference:"PAY-#{SecureRandom.hex(12)}",mode:Payments::Pesapal::Configuration.mode,status:'submitting',submitted_at:Time.current)
    end
    begin
      data=Payments::Gateway.client(attempt.mode).submit(attempt)
      uri=URI.parse(data.fetch('redirect_url'))
      raise Payments::Gateway::Uncertain,'Unexpected checkout response' unless uri.is_a?(URI::HTTPS)&&uri.userinfo.nil?&&uri.host==URI(Payments::Pesapal::Configuration.base(attempt.mode)).host && data['merchant_reference']==attempt.reference && data['order_tracking_id'].to_s.match?(/\A[0-9a-f-]{36}\z/i)
      attempt.update!(tracking_id:data['order_tracking_id'],checkout_url:uri.to_s,status:'pending')
      Payments::Policy.audit(actor,'payment.initiated',attempt)
      Payments::Notifications.send('payment_initiated',order)
    rescue StandardError
      attempt.update!(status:'uncertain',error_code:'submission_unconfirmed')
      raise Payments::Gateway::Uncertain,'Checkout submission could not be confirmed. Support must reconcile this attempt before another charge is attempted.'
    end
    attempt
  end
end
