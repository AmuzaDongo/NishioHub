class Billing::CommissionRule < ApplicationRecord
  self.table_name = "billing_commission_rules"
  belongs_to :created_by,class_name:'User'
  validates :basis_points,numericality:{only_integer:true,greater_than_or_equal_to:0,less_than_or_equal_to:10000}
  validates :scope_type,inclusion:{in:%w[global Service User PlatformProgram Event Category]}
  validates :effective_at,presence:true
  validate { errors.add(:ends_at,'must follow effective date') if ends_at && effective_at && ends_at<=effective_at }
  attr_readonly :basis_points,:scope_type,:scope_id,:effective_at,:created_by_id
end
