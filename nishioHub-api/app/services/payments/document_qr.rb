require 'rqrcode'

module Payments::DocumentQr
  def self.call(document)
    url = MailIdentity.url("/billing/orders/#{document.order_id}/invoices/#{document.id}")
    {url: url, modules: RQRCode::QRCode.new(url, level: :m).modules, quiet_zone: 4}
  end
end
