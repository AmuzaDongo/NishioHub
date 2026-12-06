class Billing::LedgerTransaction < ApplicationRecord
  self.table_name = "billing_ledger_transactions"
  belongs_to :order,class_name:'Billing::Order',optional:true
  has_many :ledger_entries,class_name:'Billing::LedgerEntry'
  def readonly? = persisted?
end
