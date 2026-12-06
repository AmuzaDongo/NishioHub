# Compatibility entry points retained for existing administrative tools.
class PlatformMailer < ApplicationMailer
  def verification
    @heading='Verify your NishioHub email';@body='Confirm your email. This link expires in 30 minutes.';@button='Verify Email';@reference=nil
    @url=frontend_url("/verify-email?token=#{CGI.escape(EmailToken.encode(params[:user].email,purpose:'verification',auth_version:params[:user].auth_version))}")
    mail(to:params[:user].email,from:MailIdentity.from('account'),reply_to:MailIdentity::SUPPORT,subject:@heading){|f|f.html{render 'communication_mailer/transactional'};f.text{render 'communication_mailer/transactional'}}
  end
  def test_email
    @heading='NishioHub email delivery test';@body='This test confirms the email configuration.';@button='Open NishioHub';@url=frontend_url;@reference=nil
    mail(to:params[:user].email,subject:@heading){|f|f.html{render 'communication_mailer/transactional'};f.text{render 'communication_mailer/transactional'}}
  end
end
