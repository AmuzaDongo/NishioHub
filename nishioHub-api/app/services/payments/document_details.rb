module Payments::DocumentDetails
  def self.issuer
    setting = SystemSetting.current
    config = setting.config
    {name: config['organization_name'], platform_name: config['platform_name'], tagline: config['tagline'],
     email: MailIdentity::INFO, support_email: config['support_email'], phone: config['support_phone'],
     address: 'Kiwatule, Kampala, Uganda', website: MailIdentity.frontend}
  end

  def self.invoice_snapshot(order)
    {name: order.payer.full_name, email: order.payer.email, phone: order.payer.phone_number,
     beneficiary: order.beneficiary.full_name, title: order.title, total: order.total, currency: order.currency,
     issuer: issuer, months: order.snapshot['months'], description: order.snapshot['description'],
     features: order.snapshot['feature_labels'] || []}
  end

  def self.call(document, actor: nil)
    order = document.order
    # Identity and prices remain those issued; payment status is deliberately live.
    original = order.documents.find_by(kind: 'invoice')
    snapshot = (original&.snapshot || {}).merge(document.snapshot || {})
    supplier = snapshot['issuer'].presence || issuer.stringify_keys
    subscription = Billing::Subscription.find_by(order: order)
    payable = document.kind == 'invoice' && order.status == 'pending' && (!order.expires_at || order.expires_at > Time.current)
    setting = SystemSetting.current
    logo = Rails.application.routes.url_helpers.rails_storage_proxy_path(setting.logo.blob, only_path: true) if setting.logo.attached?
    status = if document.kind == 'credit_note' || order.status == 'reversed'
      'Reversed'
    elsif order.status == 'paid'
      'Paid'
    elsif order.status == 'pending'
      payable ? 'Due' : 'Expired'
    else
      order.status.humanize
    end
    {id: document.id, kind: document.kind, reference: document.reference, issued_at: document.created_at.iso8601,
     due_at: order.expires_at&.iso8601, order_id: order.id, order_reference: order.reference, status: status,
     paid_at: order.paid_at&.iso8601, currency: order.currency,
     issuer: supplier.merge('logo_url' => logo),
     customer: {name: snapshot['name'] || snapshot['payer'] || order.payer.full_name,
                email: snapshot['email'], phone: snapshot['phone'], beneficiary: snapshot['beneficiary'] || order.beneficiary.full_name},
     title: snapshot['title'] || order.title, description: snapshot['description'], features: snapshot['features'] || [],
     items: [{description: snapshot['title'] || order.title, quantity: 1, unit_price: order.subtotal, amount: order.subtotal,
              months: snapshot['months'] || order.snapshot['months'], period_start: subscription&.starts_at&.iso8601,
              period_end: subscription&.ends_at&.iso8601}],
     subtotal: order.subtotal, discount: order.discount, funding: order.funding, tax: order.tax, total: order.total,
     can_pay: payable && actor&.id == order.payer_id && Payments::Policy.adult?(actor), checkout_path: "/checkout/#{order.id}",
     checkout_url: MailIdentity.url("/checkout/#{order.id}"), qr: Payments::DocumentQr.call(document),
     policy: order.snapshot['policy'], certified_tax_invoice: false}
  end
end
