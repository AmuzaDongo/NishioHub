class IntegrationDefinition < ApplicationRecord
  belongs_to :updated_by, class_name: 'User', optional: true
  validates :provider_key, uniqueness: true, format: {with: /\A[a-z][a-z0-9_]{1,49}\z/}
  validates :name, :label, presence: true, length: {maximum: 100}
  validates :description, presence: true, length: {maximum: 1000}
  validates :category, inclusion: {in: IntegrationCatalog::CATEGORIES}
  validate do
    if docs_url.present?
      uri = URI.parse(docs_url) rescue nil
      errors.add(:docs_url, 'must be an HTTPS URL without credentials') unless docs_url.length <= 2048 && uri.is_a?(URI::HTTPS) && uri.host.present? && uri.userinfo.nil?
    end
    valid = fields.is_a?(Array) && fields.size <= 20 && fields.all? do |field|
      field.is_a?(Hash) && (field.keys-%w[key label secret required]).empty? && field['key'].is_a?(String) &&
        field['key'].match?(/\A[a-z][a-z0-9_]{1,49}\z/) && field['label'].is_a?(String) && field['label'].length.between?(1,100) &&
        [true,false].include?(field['secret']) && [true,false].include?(field.fetch('required',true))
    end
    errors.add(:fields, 'must contain up to 20 unique, valid field definitions') unless valid && fields.map{|field|field['key']}.uniq.size == fields.size
  end
  def catalog_entry
    {key: provider_key, name: name, category: category, label: label, description: description, docs_url: docs_url,
     fields: fields.map(&:symbolize_keys), custom: true, connector_available: false, definition_version: lock_version, environments: ['live']}
  end
end
