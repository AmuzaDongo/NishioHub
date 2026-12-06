class Api::V1::MailtrapWebhooksController < ActionController::API
  # JSON envelope only, configured in Mailtrap. Verify untouched bytes before parsing.
  def create
    secret=MailtrapConnection.webhook_secret.to_s
    return head :service_unavailable if secret.blank?
    return head :payload_too_large if request.content_length.to_i>1.megabyte
    raw=request.body.read(1.megabyte+1)
    return head :payload_too_large if raw.bytesize>1.megabyte
    signature=request.headers['Mailtrap-Signature'].to_s
    expected=OpenSSL::HMAC.hexdigest('SHA256',secret,raw)
    return head :unauthorized unless signature.match?(/\A[0-9a-f]{64}\z/) && ActiveSupport::SecurityUtils.secure_compare(expected,signature)
    payload=JSON.parse(raw)
    events=payload.is_a?(Hash) ? payload['events'] : nil
    return head :unprocessable_entity unless events.is_a?(Array) && events.size<=1000 && events.all?{|e|e.is_a?(Hash)}
    events.each{|event|MailtrapEventProcessor.call(event)}
    head :ok
  rescue JSON::ParserError,ArgumentError,TypeError
    head :unprocessable_entity
  end
end
