class Billing::Authorization < ApplicationRecord
  self.table_name = "billing_authorizations"
  belongs_to :payer,class_name:'User'
  belongs_to :beneficiary,class_name:'User'
  belongs_to :verified_by,class_name:'User'
  validates :relationship,inclusion:{in:%w[guardian school organization sponsor]}
  validates :evidence_reference,presence:true,length:{maximum:500}
  validates :expires_at,presence:true
end
