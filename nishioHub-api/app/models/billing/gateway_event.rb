class Billing::GatewayEvent < ApplicationRecord
  self.table_name = "billing_gateway_events"
  belongs_to :payment_attempt,class_name:'Billing::PaymentAttempt'
  def readonly? = persisted?
end
