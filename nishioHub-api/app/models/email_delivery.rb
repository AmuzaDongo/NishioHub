class EmailDelivery < ApplicationRecord
  STATUSES=%w[pending queued sending sent delivered deferred bounced failed complained suppressed uncertain].freeze
  belongs_to :user,optional:true
  validates :sender_email,inclusion:{in:[MailIdentity::INFO,MailIdentity::SUPPORT]}
  validates :sender_name,:subject,format:{without:/[\r\n]/}
  validates :recipient_email,format:{without:/[\r\n]/}
  validates :status,inclusion:{in:STATUSES}
  validates :event,inclusion:{in:EmailCatalog::EVENTS.keys}
  validates :recipient_email,format:{with:URI::MailTo::EMAIL_REGEXP},length:{maximum:254}
  validates :idempotency_key,presence:true
  after_create_commit :enqueue
  def enqueue
    EmailDeliveryJob.perform_later(id)
    self.class.where(id:id,status:'pending').update_all(status:'queued',queued_at:Time.current)
  rescue StandardError=>error
    Rails.logger.error({event:'email_enqueue_failed',delivery_id:id,error:error.class.name}.to_json)
    # Pending outbox rows are recovered by the recurring dispatch task.
  end
  def self.record!(event:,recipient:,key:,user:nil,source:nil,category:nil)
    definition=EmailCatalog.fetch(event);category||=definition[0]
    raise ArgumentError unless (MailIdentity::NAMES.keys+['general']).include?(category)
    create_or_find_by!(idempotency_key:Digest::SHA256.hexdigest(key)){|d|d.assign_attributes(event:event,recipient_email:recipient.to_s.strip.downcase,user:user,source_type:source&.class&.name,source_id:source&.id,category:category,sender_email:MailIdentity.address(category),sender_name:MailIdentity.name(category),subject:definition[1])}
  end
  def correlation_reference
    OpenSSL::HMAC.hexdigest('SHA256',Rails.application.secret_key_base,"email-delivery:#{id}:#{created_at.to_i}")
  end
  def permitted?
    return false if EmailDelivery.where(recipient_email:recipient_email,status:%w[bounced complained]).where.not(id:id).exists?
    return false if !EmailCatalog::ESSENTIAL.include?(event) && EmailDelivery.where(recipient_email:recipient_email,status:'suppressed',error_message:'ProviderUnsubscribe').exists?
    if source_type=='InquiryEntry'
      entry=InquiryEntry.find_by(id:source_id)
      return event=='inquiry_reply' && entry && recipient_email==entry.public_inquiry.email && entry.email_permitted?
    end
    return source_type=='PublicInquiry' && %w[inquiry_received inquiry_staff].include?(event) && PublicInquiry.exists?(id:source_id) unless user
    return false if !user.is_active?&&!%w[suspended password_changed email_changed].include?(event)
    return false if recipient_email!=user.email&&!%w[email_changed password_changed].include?(event)
    return true if EmailCatalog::ESSENTIAL.include?(event)
    if source_type=='Notification'
      notification=Notification.find_by(id:source_id,user_id:user_id)
      return false unless notification && !notification.read?
    end
    # Age/guardian verification is not available for learners. Optional email remains closed for them.
    adult=user.platform_admin?||(user.mentor_application&.status=='approved'&&user.mentor_application.date_of_birth&&user.mentor_application.date_of_birth<=18.years.ago.to_date)
    topic=category=='general' ? 'messages' : category
    adult&&user.is_verified?&&user.email_preference&.topics&.fetch(topic,false)==true
  end
end
