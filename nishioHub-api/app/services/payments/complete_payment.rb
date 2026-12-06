module Payments::CompletePayment
  def self.call(order,attempt)
    return if order.status=='paid'
    if order.total.positive? && (!attempt || attempt.order_id!=order.id || attempt.status!='completed' || !attempt.verified_at)
      raise Payments::Gateway::Unavailable,'A verified payment attempt is required'
    end
    raise Payments::Gateway::Unavailable,'Reversed orders cannot be reactivated' if order.status=='reversed'
    order.update!(status:'paid',paid_at:Time.current)
    if order.total.positive?
      entries=[{account:'gateway_receivable',amount:order.total}]
      if order.provider_id
        payable=order.total-order.commission_amount
        entries<<{account:'mentor_payable',owner_id:order.provider_id,amount:-payable} if payable.positive?
        entries<<{account:'platform_revenue',amount:-order.commission_amount} if order.commission_amount.positive?
        Billing::Earning.create!(order:order,mentor:order.provider,gross:order.total,commission:order.commission_amount,amount:payable,currency:order.currency)
      else
        entries<<{account:'deferred_revenue',amount:-order.total}
      end
      Payments::Ledger.post!(reference:"collection-#{order.id}",currency:order.currency,kind:'collection',entries:entries,order:order)
    end
    case order.source
    when Booking
      order.source.update!(payment_status:'completed')
    when Billing::Price
      source=order.source
      previous=Billing::Subscription.where(beneficiary_id:order.beneficiary_id,cancelled_at:nil).where('ends_at > ?',Time.current).maximum(:ends_at)
      start=previous || Time.current
      Billing::Subscription.create!(payer:order.payer,beneficiary:order.beneficiary,plan:source.plan,price:source,order:order,starts_at:start,ends_at:start+order.snapshot.fetch('months').months,features:order.snapshot.fetch('features'),seat_limit:order.snapshot['seat_limit'])
      Payments::Notifications.send('subscription_activated',order)
    end
    # Program admission/event registration remain separate; payment never overrides eligibility.
    order.update!(fulfilled_at:Time.current)
    Billing::Document.create!(order:order,kind:'receipt',reference:"RCT-#{order.reference}",snapshot:{payer:order.payer.full_name,beneficiary:order.beneficiary.full_name,title:order.title,total:order.total,currency:order.currency,paid_at:order.paid_at.iso8601,method:attempt&.payment_method})
    Payments::Notifications.send('payment_confirmed',order)
    Payments::Policy.audit(nil,'payment.completed',order,{attempt_id:attempt&.id})
  end
  def self.reverse(order,attempt)
    return if order.status=='reversed'
    return unless order.status=='paid'
    original=Billing::LedgerTransaction.find_by(reference:"collection-#{order.id}")
    if original
      Payments::Ledger.post!(reference:"reversal-#{order.id}",currency:order.currency,kind:'reversal',order:order,entries:original.ledger_entries.map{|entry|{account:entry.account,owner_id:entry.owner_id,amount:-entry.amount}})
    end
    Billing::Earning.where(order:order).update_all(status:'reversed',updated_at:Time.current)
    Billing::Subscription.where(order:order).update_all(cancelled_at:Time.current,updated_at:Time.current)
    if order.source.is_a?(Booking)
      order.source.update!(payment_status:'refunded',status:order.source.status=='completed' ? 'completed' : 'cancelled')
    elsif order.source.is_a?(Billing::Offering) && order.source.source.is_a?(Event)
      EventRegistration.where(event:order.source.source,user:order.beneficiary,status:'registered',attended_at:nil).find_each{|registration|registration.update!(status:'cancelled')}
    end
    order.update!(status:'reversed')
    Billing::Request.where(order:order,kind:'refund',status:%w[approved submitted uncertain]).update_all(status:'completed',completed_at:Time.current)
    Billing::Document.create!(order:order,kind:'credit_note',reference:"CR-#{order.reference}",snapshot:{title:order.title,total:order.total,currency:order.currency})
    Payments::Policy.audit(nil,'payment.reversed',order,{attempt_id:attempt.id})
    Payments::Notifications.send('payment_reversed',order)
  end
end
