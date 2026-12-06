class EmailPreference < ApplicationRecord
  TOPICS=%w[mentorship programs events learning achievements messages newsletters promotional].freeze
  belongs_to :user
  validates :user_id,uniqueness:true
  validate do
    errors.add(:topics,'contains invalid preferences') unless topics.is_a?(Hash)&&(topics.keys-TOPICS).empty?&&topics.values.all?{|value|[true,false].include?(value)}
    errors.add(:topics,'marketing is not enabled') if topics.is_a?(Hash)&&%w[newsletters promotional].any?{|key|topics[key]==true}
  end
  def effective = TOPICS.index_with{|key|topics.fetch(key,false)}
end
