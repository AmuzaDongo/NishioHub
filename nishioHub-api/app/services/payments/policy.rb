module Payments::Policy
  def self.config = SystemSetting.current.finance_config
  def self.audit(actor,action,target,details={}) = Billing::AuditLog.create!(actor:actor,action:action,target:target,details:details)
  def self.authorize!(user,permission='finance.read')
    raise Administration::Rejected,'Financial permission required' unless user&.is_active? && user.management_permission?(permission)
  end
  def self.adult?(user)
    birth=user.profile&.birth_date || user.mentor_application&.date_of_birth
    birth && birth<=18.years.ago.to_date
  end
  def self.payer!(payer,beneficiary)
    raise Administration::Rejected,'Complete your date of birth before using billing. An adult guardian or authorized institution must manage payments for learners under 18.' unless adult?(payer)
    return if payer.id==beneficiary.id
    allowed=Billing::Authorization.where(payer:payer,beneficiary:beneficiary).where('expires_at > ?',Time.current).exists?
    raise Administration::Rejected,'A verified guardian, institutional or sponsor relationship is required' unless allowed
  end
  def self.scope(actor)
    Billing::Order.where('payer_id = :id OR beneficiary_id = :id',id:actor.id)
  end
  def self.read_scope(actor)
    actor.management_permission?('finance.read') ? Billing::Order.all : scope(actor)
  end
  def self.entitled?(user,feature)
    Billing::Subscription.active.where(beneficiary:user).where('features @> ?::jsonb',[feature].to_json).exists?
  end
end
