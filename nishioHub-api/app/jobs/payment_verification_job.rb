class PaymentVerificationJob < ApplicationJob
  queue_as :default
  retry_on Payments::Gateway::Unavailable,wait:30.seconds,attempts:5
  def perform(id)
    Payments::VerifyPayment.call(Billing::PaymentAttempt.find(id))
  end
end
