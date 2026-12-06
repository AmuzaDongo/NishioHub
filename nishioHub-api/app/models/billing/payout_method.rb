class Billing::PayoutMethod < ApplicationRecord
  self.table_name='billing_payout_methods'
  belongs_to :user
  belongs_to :verified_by,class_name:'User',optional:true
  validates :label,presence:true,length:{maximum:100}
  def details=(value)
    self.encrypted_details=PlatformIntegration.encryptor.encrypt_and_sign(value,purpose:'payout-details')
  end
  def details = PlatformIntegration.encryptor.decrypt_and_verify(encrypted_details,purpose:'payout-details')
end
