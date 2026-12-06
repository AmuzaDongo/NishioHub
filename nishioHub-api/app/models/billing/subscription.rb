class Billing::Subscription < ApplicationRecord
  self.table_name = "billing_subscriptions"
  belongs_to :payer,class_name:'User'
  belongs_to :beneficiary,class_name:'User'
  belongs_to :plan,class_name:'Billing::Plan'
  belongs_to :price,class_name:'Billing::Price'
  belongs_to :order,class_name:'Billing::Order'
  scope :active, -> {where(cancelled_at:nil).where('starts_at <= ? AND ends_at > ?',Time.current,Time.current)}
end
