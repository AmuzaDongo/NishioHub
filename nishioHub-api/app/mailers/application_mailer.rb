class ApplicationMailer < ActionMailer::Base
  default from: ->{MailIdentity.from('general')},reply_to: ->{MailIdentity::SUPPORT}
  layout 'mailer'
  self.delivery_job=ActionMailer::MailDeliveryJob
  after_action :configure_smtp_transport
  helper_method :frontend_url
  private
  def configure_smtp_transport
    return if Rails.env.test? || action_name=='preview'
    raise Net::SMTPServerBusy,'Mailtrap is paused' if MailIdentity.paused?
    message.delivery_method(:smtp,MailtrapConnection.settings)
  end
  public
  def frontend_url(path='/') = MailIdentity.url(path)
end
