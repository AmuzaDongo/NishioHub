class Billing::AuditLog < ApplicationRecord
  self.table_name = "billing_audit_logs"
  belongs_to :actor,class_name:'User',optional:true
  belongs_to :target,polymorphic:true
  def readonly? = persisted?
end
