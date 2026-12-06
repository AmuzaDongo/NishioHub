require 'net/smtp'
require 'openssl'
require 'timeout'

# Dashboard secrets are encrypted in PlatformIntegration. Environment settings
# remain a fallback until dashboard SMTP credentials are saved.
module MailtrapConnection
  class ConfigurationError < ArgumentError;end
  HOSTS=%w[sandbox.smtp.mailtrap.io live.smtp.mailtrap.io].freeze
  def self.isolated?
    Rails.env.development? || Rails.env=='staging' || ENV['APP_ENV'].in?(%w[development staging])
  end
  def self.saved
    PlatformIntegration.find_by(provider_key:'mailtrap')&.credentials || {}
  end
  def self.environment
    host=(saved['smtp_host'].presence || ENV['MAILTRAP_SMTP_HOST']).to_s.strip.downcase
    host=='sandbox.smtp.mailtrap.io' ? 'sandbox' : 'live'
  rescue ActiveSupport::MessageEncryptor::InvalidMessage
    'sandbox'
  end
  def self.settings(overrides:nil,use_database:true)
    values=overrides || (use_database ? saved : {})
    dashboard=values['smtp_host'].present?
    host=dashboard ? values['smtp_host'].to_s : ENV['MAILTRAP_SMTP_HOST'].to_s
    host=host.strip.downcase
    raw_port=(dashboard ? values.fetch('smtp_port','587') : ENV.fetch('MAILTRAP_SMTP_PORT','587')).to_s.strip
    raise ConfigurationError,'SMTP port must be a number: use 587, 2525 or 25 for STARTTLS.' unless raw_port.match?(/\A\d+\z/)
    port=raw_port.to_i
    username=dashboard ? values['smtp_username'].to_s : ENV['MAILTRAP_SMTP_USERNAME'].to_s
    password=dashboard ? values['smtp_password'].to_s : ENV['MAILTRAP_SMTP_PASSWORD'].to_s
    raise ConfigurationError,'Choose sandbox.smtp.mailtrap.io or live.smtp.mailtrap.io as the SMTP host, without https:// or a port.' unless HOSTS.include?(host)
    raise ConfigurationError,'Use SMTP port 587, 2525 or 25 for STARTTLS. Port 465 uses a different TLS mode and is not supported by this transport.' unless [25,587,2525].include?(port)
    if required_host && host!=required_host
      raise ConfigurationError,"The Rails API is running in #{Rails.env}. This environment requires #{required_host} with its matching Mailtrap credentials. Frontend environment files do not change the API environment."
    end
    raise ConfigurationError,'Enter the SMTP username from the matching Mailtrap integration.' if username.blank?
    raise ConfigurationError,'Enter the SMTP password from the matching Mailtrap integration.' if password.blank?
    raise ConfigurationError,'SMTP username and password must not contain line breaks.' if [username,password].any?{|value|value.match?(/[\r\n\u0000]/)}
    {address:host,port:port,user_name:username,password:password,domain:'nishiohub.com',authentication: :plain,enable_starttls:true,openssl_verify_mode:'peer',open_timeout:4,read_timeout:6}
  end
  def self.required_host
    return 'sandbox.smtp.mailtrap.io' if isolated?
    'live.smtp.mailtrap.io' if Rails.env.production?
  end
  def self.configuration_error
    settings
    nil
  rescue ConfigurationError=>error
    error.message
  rescue ActiveSupport::MessageEncryptor::InvalidMessage
    'Stored SMTP settings cannot be opened. Remove and re-save the SMTP credentials.'
  end
  def self.presence
    values=saved
    if values['smtp_host'].present?
      {username_present:values['smtp_username'].present?,password_present:values['smtp_password'].present?}
    else
      {username_present:ENV['MAILTRAP_SMTP_USERNAME'].present?,password_present:ENV['MAILTRAP_SMTP_PASSWORD'].present?}
    end
  rescue ActiveSupport::MessageEncryptor::InvalidMessage
    {username_present:false,password_present:false}
  end
  def self.configured?
    settings
    true
  rescue ArgumentError,ActiveSupport::MessageEncryptor::InvalidMessage
    false
  end
  def self.webhook_secret
    saved['webhook_signing_secret'].presence || ENV['MAILTRAP_WEBHOOK_SIGNING_SECRET'].to_s
  rescue ActiveSupport::MessageEncryptor::InvalidMessage
    ''
  end
  def self.dashboard_managed?
    saved['smtp_host'].present?
  rescue ActiveSupport::MessageEncryptor::InvalidMessage
    false
  end
  def self.fingerprint
    OpenSSL::HMAC.hexdigest('SHA256',Rails.application.secret_key_base,settings.values.map(&:to_s).join("\0"))
  end
  def self.check(configuration=nil)
    authenticate(configuration || settings)
    {success:true,http_status:nil,message:'Mailtrap SMTP authentication verified. No message was sent.'}
  rescue ArgumentError
    {success:false,http_status:nil,message:'Mailtrap SMTP configuration is incomplete or invalid. Update the saved SMTP settings.'}
  rescue Net::SMTPAuthenticationError
    {success:false,http_status:nil,message:'Mailtrap rejected SMTP authentication. Check the saved SMTP credentials.'}
  rescue Net::OpenTimeout,Net::ReadTimeout,Timeout::Error
    {success:false,http_status:nil,message:'Mailtrap SMTP check timed out. Check outbound network access and retry.'}
  rescue Net::SMTPError,SocketError,IOError,SystemCallError,OpenSSL::SSL::SSLError
    {success:false,http_status:nil,message:'Mailtrap could not be reached securely. Check SMTP configuration and network access.'}
  end
  def self.authenticate(configuration)
    smtp=Net::SMTP.new(configuration.fetch(:address),configuration.fetch(:port))
    smtp.open_timeout=4;smtp.read_timeout=6
    context=OpenSSL::SSL::SSLContext.new
    context.set_params(verify_mode:OpenSSL::SSL::VERIFY_PEER)
    smtp.enable_starttls(context)
    Timeout.timeout(12) do
      smtp.start(configuration.fetch(:domain),configuration.fetch(:user_name),configuration.fetch(:password),:plain) { }
    end
    true
  end
end
