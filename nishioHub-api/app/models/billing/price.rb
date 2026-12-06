class Billing::Price < ApplicationRecord
  self.table_name = "billing_prices"
  belongs_to :plan,class_name:'Billing::Plan'
  validates :amount, numericality:{only_integer:true,greater_than_or_equal_to:0,less_than_or_equal_to:1000000000000}
  validates :months,numericality:{only_integer:true,greater_than:0,less_than_or_equal_to:120}
  validates :eligibility,inclusion:{in:%w[all primary secondary university career professionals]}
  validates :currency,inclusion:{in:Payments::Money::CURRENCIES}
  validates :effective_at,presence:true
  attr_readonly :amount,:currency,:months,:eligibility,:plan_id
end
