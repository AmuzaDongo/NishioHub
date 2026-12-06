# Services in app/services belong to Zeitwerk. Requiring them here pins stale
# modules across development reloads and can break newly reloaded controllers.
Rails.application.config.to_prepare do
  MailIdentity.validate_configuration!
end
Rails.application.configure do
  config.action_mailer.raise_delivery_errors=true
  config.action_mailer.logger=nil # Do not log rendered bodies, reset tokens or SMTP exchanges.
  config.active_job.queue_adapter=Rails.env.test? ? :test : :solid_queue
  if Rails.env.test?
    config.action_mailer.delivery_method=:test
  elsif ENV['MAILTRAP_SMTP_HOST'].present?
    config.action_mailer.delivery_method=:smtp
    config.action_mailer.smtp_settings={} # SMTP settings are resolved per message, including dashboard changes.
  else
    config.action_mailer.delivery_method=:test # Unconfigured delivery jobs fail closed before reaching this adapter.
  end
end
