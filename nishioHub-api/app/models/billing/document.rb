class Billing::Document < ApplicationRecord
  self.table_name = "billing_documents"
  belongs_to :order,class_name:'Billing::Order'
  validates :kind,inclusion:{in:%w[invoice receipt credit_note]}
  def readonly? = persisted?
end
