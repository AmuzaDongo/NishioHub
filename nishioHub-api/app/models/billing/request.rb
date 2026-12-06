class Billing::Request < ApplicationRecord
  self.table_name = "billing_requests"
  belongs_to :requester,class_name:'User'
  belongs_to :order,class_name:'Billing::Order',optional:true
  belongs_to :approver,class_name:'User',optional:true
  validates :kind,inclusion:{in:%w[refund payout dispute]}
  validates :status,inclusion:{in:%w[requested approved submitted completed rejected uncertain]}
  validates :amount,numericality:{only_integer:true,greater_than:0}
  validates :currency,inclusion:{in:Payments::Money::CURRENCIES}
  validates :reason,presence:true,length:{maximum:2000}
  before_destroy {throw :abort}
end
