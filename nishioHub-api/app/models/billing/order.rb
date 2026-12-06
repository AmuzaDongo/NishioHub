class Billing::Order < ApplicationRecord
  self.table_name = "billing_orders"
  belongs_to :payer,class_name:'User'
  belongs_to :beneficiary,class_name:'User'
  belongs_to :provider,class_name:'User',optional:true
  belongs_to :source,polymorphic:true
  has_many :payment_attempts,class_name:'Billing::PaymentAttempt',dependent: :restrict_with_error
  has_many :documents,class_name:'Billing::Document',dependent: :restrict_with_error
  has_many :ledger_transactions,class_name:'Billing::LedgerTransaction',dependent: :restrict_with_error
  validates :reference,:title,:idempotency_key,presence:true
  validates :currency,inclusion:{in:Payments::Money::CURRENCIES}
  validates :status,inclusion:{in:%w[pending paid reversed cancelled expired review]}
  before_destroy {errors.add(:base,'Financial records cannot be deleted');throw :abort}
  def receipt = documents.find_by(kind:'receipt')
end
