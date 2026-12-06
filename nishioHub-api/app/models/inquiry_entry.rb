class InquiryEntry < ApplicationRecord
  belongs_to :public_inquiry
  belongs_to :author,class_name:'User',optional:true
  validates :kind,inclusion:{in:%w[note reply]}
  before_validation {self.body=body.to_s.strip}
  validates :body,length:{minimum:2,maximum:4000}
  validates :client_nonce,format:{with:/\A[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}\z/i}
  def email_permitted?
    kind=='reply' && !public_inquiry.restricted_contact? && author&.is_active? && author.management_permission?('system.manage')
  end
end
