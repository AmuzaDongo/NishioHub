class Billing::PaymentAttempt < ApplicationRecord
  self.table_name = "billing_payment_attempts"
  belongs_to :order,class_name:'Billing::Order'
  validates :mode,inclusion:{in:%w[sandbox production]}
  validates :status,inclusion:{in:%w[created submitting pending completed failed reversed invalid uncertain]}
  before_destroy {throw :abort}
end
