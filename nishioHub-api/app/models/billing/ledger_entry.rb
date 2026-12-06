class Billing::LedgerEntry < ApplicationRecord
  self.table_name = "billing_ledger_entries"
  belongs_to :ledger_transaction,class_name:'Billing::LedgerTransaction'
  belongs_to :owner,class_name:'User',optional:true
  validates :amount,numericality:{only_integer:true}
  def readonly? = persisted?
end
