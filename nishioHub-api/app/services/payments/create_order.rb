module Payments::CreateOrder
  def self.call(actor:,kind:,id:,key:,beneficiary_id:nil)
    raise Administration::Rejected.new('A valid checkout identifier is required',:unprocessable_entity) unless key.to_s.match?(/\A[0-9a-f-]{36}\z/i)
    beneficiary=beneficiary_id.present? ? User.find(beneficiary_id) : actor
    Payments::Policy.payer!(actor,beneficiary)
    Billing::Order.transaction do
      actor.lock!('FOR NO KEY UPDATE')
      old=Billing::Order.find_by(payer:actor,idempotency_key:key)
      if old
        raise Administration::Rejected.new('Checkout identifier already used',:conflict) unless old.snapshot['purchase_kind']==kind && old.snapshot['purchase_id']==id.to_i && old.beneficiary_id==beneficiary.id
        return old
      end
      provider=nil;features={};currency='UGX';source=nil;commission=0
      case kind
      when 'booking'
        source=Booking.lock.find(id)
        raise Administration::Rejected,'Only the authorized learner or their verified payer can pay this booking' unless source.mentee_id==beneficiary.id
        raise Administration::Rejected.new('Booking is not payable',:unprocessable_entity) unless source.status.in?(%w[pending confirmed])&&source.payment_status!='completed'&&source.scheduled_at>Time.current
        existing=Billing::Order.where(source:source,status:%w[pending paid]).first
        return existing if existing&.payer_id==actor.id
        raise Administration::Rejected.new('A payment request already exists for this booking',:conflict) if existing
        provider=source.mentor;currency=source.billing_currency.presence||provider.mentor_profile.currency;amount=Payments::Money.minor(source.total_price,currency);title=source.session_title.presence||source.service.title
        commission=commission_for(source.service,provider)
      when 'membership'
        source=Billing::Price.joins(:plan).where(active:true,billing_plans:{published:true}).where('effective_at <= ?',Time.current).find(id)
        newer=source.plan.prices.where(active:true,months:source.months,currency:source.currency,eligibility:source.eligibility).where('effective_at <= ?',Time.current).where('effective_at > ? OR (effective_at = ? AND id > ?)',source.effective_at,source.effective_at,source.id).exists?
        raise Administration::Rejected.new('This membership price changed. Refresh the pricing page.',:conflict) if newer
        # Category rates require staff-verified eligibility, rather than self-selection at checkout.
        raise Administration::Rejected,'This rate requires verified eligibility' unless source.eligibility=='all'
        raise Administration::Rejected,'Institutional packages require an approved billing contract' unless source.plan.audience=='individual'
        amount=source.amount;currency=source.currency;title=source.plan.name;features={description:source.plan.presentation['subtitle'],feature_labels:source.plan.features.map{|key|source.plan.presentation.fetch('feature_labels',{}).fetch(key,key.humanize)},features:source.plan.features,months:source.months,plan_id:source.plan_id,seat_limit:source.plan.seat_limit}
      when 'offering'
        source=Billing::Offering.where(published:true).find(id);item=source.source
        public_item=case item
          when PlatformProgram then item.status=='active'&&ProgramMembership.active.where(platform_program:item,user:beneficiary).exists?
          when PlatformResource then item.published?&&!item.archived?&&item.deleted_at.nil?&&item.visibility=='platform'
          when Event then item.status=='published'
          else false
        end
        raise Administration::Rejected,'This offering is unavailable' unless public_item
        item.lock!
        existing=Billing::Order.where(source:source,beneficiary:beneficiary,status:%w[pending paid]).where('expires_at > ? OR status = ?',Time.current,'paid').first
        if existing
          raise Administration::Rejected,'Another authorized payer already manages this purchase' unless existing.payer_id==actor.id
          return existing
        end
        if item.is_a?(Event)
          raise Administration::Rejected.new('This event is not accepting purchases',:unprocessable_entity) unless item.status=='published'&&item.ends_at>Time.current
          registration=item.event_registrations.find_by(user:beneficiary,status:'registered')
          raise Administration::Rejected.new('This learner is already registered',:conflict) if registration
          registered=item.event_registrations.where(status:'registered').pluck(:user_id)
          reserved=Billing::Order.where(source:source,status:%w[pending paid]).where('expires_at > ? OR status = ?',Time.current,'paid').where.not(beneficiary_id:registered).distinct.count(:beneficiary_id)
          raise Administration::Rejected.new('This event is full',:unprocessable_entity) if item.capacity && registered.size+reserved>=item.capacity
        end
        amount=source.amount;currency=source.currency;title=source.title;features={policy:source.policy}
      else raise Administration::Rejected.new('Choose a supported purchase',:unprocessable_entity)
      end
      split=(amount*commission+5000)/10000
      order=Billing::Order.create!(reference:"NH-#{SecureRandom.hex(12)}",payer:actor,beneficiary:beneficiary,provider:provider,source:source,category:kind,title:title,currency:currency,subtotal:amount,total:amount,commission_bps:commission,commission_amount:split,idempotency_key:key,expires_at:1.day.from_now,snapshot:features.merge(purchase_kind:kind,purchase_id:id.to_i))
      Billing::Document.create!(order:order,kind:'invoice',reference:"INV-#{order.reference}",snapshot:Payments::DocumentDetails.invoice_snapshot(order))
      Payments::Policy.audit(actor,'order.created',order)
      if amount.zero?
        Payments::CompletePayment.call(order,nil)
      end
      order
    end
  end
  def self.commission_for(service,mentor)
    rules=Billing::CommissionRule.where('effective_at <= ?',Time.current).where('ends_at IS NULL OR ends_at > ?',Time.current)
    [['User',mentor.id],['Service',service.id],['Category',service.category_id],['global',nil]].each do |type,id|
      rule=rules.where(scope_type:type,scope_id:id).order(effective_at: :desc,id: :desc).first
      return rule.basis_points if rule
    end
    Payments::Policy.config.fetch('commission_bps',1500)
  end
end
