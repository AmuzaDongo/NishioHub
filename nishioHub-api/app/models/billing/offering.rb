class Billing::Offering < ApplicationRecord
  self.table_name = "billing_offerings"
  belongs_to :source,polymorphic:true
  validates :source_id,uniqueness:{scope: :source_type}
  validate {errors.add(:published,'cannot be active while archived') if published?&&archived_at.present?}
  validates :title,presence:true,length:{maximum:150}
  validates :source_type,inclusion:{in:%w[PlatformProgram PlatformResource Event]}
  validates :amount,numericality:{only_integer:true,greater_than_or_equal_to:0,less_than_or_equal_to:1000000000000}
  validates :currency,inclusion:{in:Payments::Money::CURRENCIES}
  validates :policy,length:{maximum:4000}
end
