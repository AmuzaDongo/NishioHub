require 'net/http'
class Payments::Pesapal::Client
  def initialize(mode=Payments::Pesapal::Configuration.mode)
    @mode=mode
  end
  def token
    credentials=Payments::Pesapal::Configuration.credentials(@mode)
    key='pesapal-token-'+Digest::SHA256.hexdigest([@mode,credentials.values].to_json)
    Rails.cache.fetch(key,expires_in:4.minutes) { request('/Auth/RequestToken',:post,credentials,authenticated:false).fetch('token') }
  end
  def submit(attempt)
    order=attempt.order;payer=order.payer
    payload={id:attempt.reference,currency:order.currency,amount:Payments::Money.major(order.total,order.currency),description:order.title.first(100),callback_url:Payments::Pesapal::Configuration.url('PESAPAL_CALLBACK_URL'),notification_id:ENV.fetch('PESAPAL_IPN_ID'),billing_address:{email_address:payer.email,first_name:payer.full_name.first(50)}}
    payload[:cancellation_url]=Payments::Pesapal::Configuration.url('PESAPAL_CANCELLATION_URL') if ENV['PESAPAL_CANCELLATION_URL'].present?
    request('/Transactions/SubmitOrderRequest',:post,payload)
  end
  def status(tracking_id) = request('/Transactions/GetTransactionStatus?'+URI.encode_www_form(orderTrackingId:tracking_id),:get)
  def register_ipn = request('/URLSetup/RegisterIPN',:post,{url:Payments::Pesapal::Configuration.url('PESAPAL_IPN_URL'),ipn_notification_type:'GET'})
  def ipns = request('/URLSetup/GetIpnList',:get)
  def cancel(tracking_id) = request('/Transactions/CancelOrder',:post,{order_tracking_id:tracking_id})
  def refund(attempt,amount,actor,reason)
    request('/Transactions/RefundRequest',:post,{confirmation_code:attempt.confirmation_code,amount:Payments::Money.major(amount,attempt.order.currency),username:actor.full_name.first(100),remarks:reason.first(100)})
  end
  def request(path,method,payload=nil,authenticated:true)
    uri=URI(Payments::Pesapal::Configuration.base(@mode)+path)
    http=Net::HTTP.new(uri.host,uri.port);http.use_ssl=true;http.open_timeout=5;http.read_timeout=15;http.write_timeout=10
    req=(method==:get ? Net::HTTP::Get : Net::HTTP::Post).new(uri)
    req['Accept']='application/json';req['Content-Type']='application/json';req['Authorization']="Bearer #{token}" if authenticated
    if payload
      # Emit the documented numeric amount without converting financial values to binary floats.
      req.body=JSON.generate(payload).sub(/"amount":"(\d+(?:\.\d+)?)"/,'"amount":\\1')
    end
    response=http.request(req)
    raise Payments::Gateway::Unavailable,'Payment provider could not process this request' unless response.code.to_i.between?(200,299) && response.body.bytesize<=2.megabytes
    data=JSON.parse(response.body)
    if data.is_a?(Hash)
      error=data['error'];bad_error=error.present? && !(error.is_a?(Hash) && error.values.all?(&:blank?))
      raise Payments::Gateway::Unavailable,'Payment provider rejected this request' if bad_error || (data['status'].present? && data['status'].to_s!='200')
    end
    data
  rescue Net::ReadTimeout,Net::OpenTimeout,Net::WriteTimeout,EOFError,IOError,SocketError,SystemCallError,OpenSSL::SSL::SSLError,JSON::ParserError,KeyError
    raise Payments::Gateway::Uncertain,'The provider response could not be confirmed. Check the payment status before retrying.'
  end
end
