class Billing::Plan < ApplicationRecord
  self.table_name = "billing_plans"
  has_many :prices, class_name:'Billing::Price', dependent: :restrict_with_error
  validate {errors.add(:published,'cannot be active while archived') if published?&&archived_at.present?}
  validates :name, presence:true, length:{maximum:100}
  validates :audience, inclusion:{in:%w[individual school university organization]}
  validate { errors.add(:features,'must be unique feature names') unless features.is_a?(Array) && features.size<=100 && features.uniq==features && features.all?{|v|v.is_a?(String)&&v.match?(/\A[a-z][a-z0-9_.]{1,79}\z/)} }
  validate do
    value=presentation
    valid=value.is_a?(Hash) && (value.keys-%w[subtitle badge tone position feature_labels]).empty?
    valid &&= %w[subtitle badge].all?{|key|!value.key?(key)||(value[key].is_a?(String)&&value[key].length<=200)}
    valid &&= !value.key?('tone') || %w[free soft featured].include?(value['tone'])
    valid &&= !value.key?('position') || (value['position'].is_a?(Integer)&&value['position'].between?(0,1000))
    if valid && value.key?('feature_labels')
      labels=value['feature_labels'];valid=labels.is_a?(Hash)&&features.is_a?(Array)&&(labels.keys-features).empty?&&labels.values.all?{|label|label.is_a?(String)&&label.present?&&label.length<=200}
    end
    errors.add(:presentation,'contains invalid display settings') unless valid
  end
  validates :seat_limit, numericality:{only_integer:true,greater_than:0},allow_nil:true
end
