module MailIdentity
  INFO='info@nishiohub.com'.freeze
  SUPPORT='support@nishiohub.com'.freeze
  NAMES={'account'=>'NishioHub Accounts','support'=>'NishioHub Support','security'=>'NishioHub Security','mentorship'=>'NishioHub Mentorship','programs'=>'NishioHub Programs','events'=>'NishioHub Events','schools'=>'NishioHub Schools','partnerships'=>'NishioHub Partnerships','learning'=>'NishioHub Learning','achievements'=>'NishioHub Achievements'}.freeze
  def self.address(category) = %w[support security].include?(category) ? SUPPORT : INFO
  def self.name(category)
    value=NAMES.fetch(category,ENV.fetch('MAILER_FROM_NAME','NishioHub'))
    raise ArgumentError,'Invalid sender display name' if value.match?(/[\r\n<>]/) || value.length>100
    value
  end
  def self.validate_configuration!
    {'MAILER_FROM_EMAIL'=>INFO,'MAILER_INFO_EMAIL'=>INFO,'MAILER_SUPPORT_EMAIL'=>SUPPORT,'MAILER_REPLY_TO'=>SUPPORT}.each do |key,expected|
      raise ArgumentError,"#{key} must use the official NishioHub identity" if ENV[key].present? && ENV[key]!=expected
    end
    name('general')
  end
  def self.from(category) = "#{name(category)} <#{address(category)}>"
  def self.reply_to(category) = %w[partnerships schools].include?(category) ? INFO : SUPPORT
  def self.frontend
    value=ENV.fetch('FRONTEND_URL','https://nishiohub.com').delete_suffix('/')
    uri=URI.parse(value)
    raise 'FRONTEND_URL must be an HTTPS origin' unless uri.is_a?(URI::HTTPS)&&uri.host&&uri.userinfo.nil?&&uri.query.nil?&&uri.fragment.nil?&&uri.path.in?(['','/'])
    value
  end
  def self.url(path) = "#{frontend}#{path}"
  def self.paused? = PlatformIntegration.find_by(provider_key:'mailtrap')&.paused? == true
  def self.configured? = !paused? && (Rails.env.test? || MailtrapConnection.configured?)
end
