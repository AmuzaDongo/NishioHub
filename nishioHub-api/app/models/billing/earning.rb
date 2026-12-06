class Billing::Earning < ApplicationRecord
  self.table_name = "billing_earnings"
  belongs_to :order,class_name:'Billing::Order'
  belongs_to :mentor,class_name:'User'
  validates :status,inclusion:{in:%w[pending available reserved paid reversed disputed]}
  before_destroy {throw :abort}
end
