module Payments::Pesapal::Configuration
  def self.mode
    value=ENV.fetch('PAYMENT_MODE','sandbox')
    raise Payments::Gateway::Unavailable,'Payment mode is invalid' unless %w[sandbox production].include?(value)
    value
  end
  def self.base(mode=self.mode)
    {'sandbox'=>'https://cybqa.pesapal.com/pesapalv3/api','production'=>'https://pay.pesapal.com/v3/api'}.fetch(mode)
  end
  def self.credentials(mode=self.mode)
    raise Payments::Gateway::Unavailable,'Gateway mode changed; reconciliation by an authorized operator is required' unless mode==self.mode
    row=PlatformIntegration.find_by(provider_key:'pesapal')
    raise Payments::Gateway::Unavailable,'Payments are paused' if row&.paused?
    if ENV['PESAPAL_CONSUMER_KEY'].present? && ENV['PESAPAL_CONSUMER_SECRET'].present?
      return {consumer_key:ENV['PESAPAL_CONSUMER_KEY'],consumer_secret:ENV['PESAPAL_CONSUMER_SECRET']}
    end
    raise Payments::Gateway::Unavailable,'Pesapal is not configured' unless row&.status=='active' && row.environment==(mode=='production' ? 'live' : 'sandbox')
    row.credentials.slice('consumer_key','consumer_secret').symbolize_keys
  end
  def self.url(key)
    uri=URI.parse(ENV.fetch(key,''))
    raise Payments::Gateway::Unavailable,'Configure the payment callback and IPN URLs on the server' unless uri.is_a?(URI::HTTPS)&&uri.host&&uri.userinfo.nil?&&uri.fragment.nil?&&uri.query.nil?
    uri.to_s
  rescue URI::InvalidURIError
    raise Payments::Gateway::Unavailable,'Invalid payment endpoint configuration'
  end
  def self.status
    ready=credentials.present? && ENV['PESAPAL_IPN_ID'].present?
    {provider:'Pesapal',mode:mode,configured:ready,ipn_configured:ENV['PESAPAL_IPN_ID'].present?,automatic_renewal:false,automated_payouts:false,refunds:'merchant approval and verified outcome required',notification_method:'GET'}
  rescue Payments::Gateway::Unavailable
    {provider:'Pesapal',mode:ENV.fetch('PAYMENT_MODE','sandbox'),configured:false,ipn_configured:false,automatic_renewal:false,automated_payouts:false,notification_method:'GET'}
  end
end
