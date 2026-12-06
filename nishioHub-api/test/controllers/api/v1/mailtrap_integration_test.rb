require 'test_helper'
require_relative '../../../support/integration_test_helpers'
class Api::V1::MailtrapIntegrationTest < ActionDispatch::IntegrationTest
  include IntegrationTestHelpers
  ROOT='/api/v1/admin/integrations/mailtrap'
  setup do
    @saved=ENV.to_h.slice('APP_ENV','MAILTRAP_SMTP_HOST','MAILTRAP_SMTP_PORT','MAILTRAP_SMTP_USERNAME','MAILTRAP_SMTP_PASSWORD','MAILTRAP_WEBHOOK_SIGNING_SECRET')
    ENV['APP_ENV']='staging';ENV['MAILTRAP_SMTP_HOST']='sandbox.smtp.mailtrap.io';ENV['MAILTRAP_SMTP_PORT']='587'
    ENV['MAILTRAP_SMTP_USERNAME']='mailtrap-test-username';ENV['MAILTRAP_SMTP_PASSWORD']='mailtrap-test-password';ENV['MAILTRAP_WEBHOOK_SIGNING_SECRET']='test-signing-secret'
    @admin=create_user(email:'mailtrap-admin@example.test',role:create_role('admin'))
    @headers=auth_headers(@admin)
    ActionMailer::Base.deliveries.clear
  end
  teardown do
    %w[APP_ENV MAILTRAP_SMTP_HOST MAILTRAP_SMTP_PORT MAILTRAP_SMTP_USERNAME MAILTRAP_SMTP_PASSWORD MAILTRAP_WEBHOOK_SIGNING_SECRET].each{|key|ENV[key]=@saved[key]}
  end
  def item
    get '/api/v1/admin/integrations',headers:@headers,params:{q:'Mailtrap'}
    assert_response :ok
    response.parsed_body['items'].find{|row|row['key']=='mailtrap'}
  end
  test 'Mailtrap appears with honest server configuration and runtime without credentials' do
    result=nil
    assert_no_difference('PlatformIntegration.count'){result=item}
    assert_equal 'server',result['management_mode']
    assert_equal 'attention',result['status']
    assert_equal 'sandbox',result['environment']
    assert result.dig('runtime','configured')
    assert result.dig('runtime','webhook_configured')
    assert_equal 'info@nishiohub.com',result.dig('runtime','from')
    assert_equal [],result['fields']
    %w[mailtrap-test-username mailtrap-test-password test-signing-secret].each{|secret|assert_not_includes response.body,secret}
    ENV.delete('MAILTRAP_SMTP_PASSWORD')
    assert_equal 'available',item['status']
    assert_not item.dig('runtime','configured')
  end
  test 'SMTP check authenticates without sending and invalidates status after server credentials change' do
    called=false
    with_provider_stub(MailtrapConnection,:authenticate,->(configuration){called=true;assert_equal 'sandbox.smtp.mailtrap.io',configuration[:address];true}) do
      post "#{ROOT}/check",headers:@headers,params:{lock_version:nil},as: :json
    end
    assert_response :ok
    assert called
    assert_equal 'active',response.parsed_body['status']
    assert_empty ActionMailer::Base.deliveries
    row=PlatformIntegration.find_by!(provider_key:'mailtrap')
    assert_equal ['configuration_fingerprint'],row.credentials.keys
    assert_not_includes row.encrypted_credentials,ENV['MAILTRAP_SMTP_PASSWORD']
    assert_not_includes IntegrationLog.all.to_json,ENV['MAILTRAP_SMTP_PASSWORD']
    ENV['MAILTRAP_SMTP_PASSWORD']='rotated-test-password'
    assert_equal 'attention',item['status']
  end
  test 'pause holds actual email jobs and resume permits delivery without losing queue records' do
    result=item
    post "#{ROOT}/status",headers:@headers,params:{action_name:'pause',lock_version:result['lock_version']},as: :json
    assert_response :ok
    assert_equal 'paused',response.parsed_body['status']
    delivery=EmailDelivery.record!(event:'test',recipient:@admin.email,user:@admin,key:'mailtrap-pause-test')
    EmailDeliveryJob.perform_now(delivery.id)
    assert_equal 'pending',delivery.reload.status
    assert_equal 'MailtrapPaused',delivery.error_message
    assert_equal 0,delivery.attempts
    assert_empty ActionMailer::Base.deliveries
    row=PlatformIntegration.find_by!(provider_key:'mailtrap')
    post "#{ROOT}/status",headers:@headers,params:{action_name:'resume',lock_version:row.lock_version},as: :json
    assert_response :ok
    EmailMaintenanceJob.perform_now
    assert_equal 'queued',delivery.reload.status
    EmailDeliveryJob.perform_now(delivery.id)
    assert_equal 'sent',delivery.reload.status
    assert_equal 1,ActionMailer::Base.deliveries.size
  end
  test 'test email is own-address only rate limited and denied while paused' do
    3.times do
      post "#{ROOT}/test-email",headers:@headers,params:{recipient:'not-allowed@example.test'},as: :json
      assert_response :accepted
    end
    assert_equal [@admin.email],EmailDelivery.where(event:'test').pluck(:recipient_email).uniq
    assert_empty ActionMailer::Base.deliveries
    post "#{ROOT}/test-email",headers:@headers,as: :json
    assert_response :too_many_requests
    PlatformIntegration.find_by!(provider_key:'mailtrap').update!(paused:true)
    post "#{ROOT}/test-email",headers:@headers,as: :json
    assert_response :unprocessable_entity
  end
  test 'sending controls retain server secrets and ordinary credential writes are rejected' do
    patch ROOT,headers:@headers,params:{integration:{credentials:{smtp_password:'browser-secret'}}},as: :json
    assert_response :forbidden
    delete ROOT,headers:@headers,params:{lock_version:nil}
    assert_response :ok
    assert_equal 'paused',response.parsed_body['status']
    assert_equal 'mailtrap-test-password',ENV['MAILTRAP_SMTP_PASSWORD']
    assert IntegrationLog.exists?(provider_key:'mailtrap',action:'disconnected')
  end
  test 'only authorized active administrators can check or send tests' do
    learner=create_mentee(email:'mailtrap-learner@example.test')
    [nil,learner].each do |user|
      post "#{ROOT}/test-email",headers:user ? auth_headers(user) : {},as: :json
      assert_response(user ? :forbidden : :unauthorized)
    end
    @admin.role.update!(permissions:['dashboard.read'])
    post "#{ROOT}/test-email",headers:@headers,as: :json
    assert_response :forbidden
    post "#{ROOT}/check",headers:@headers,as: :json
    assert_response :forbidden
  end
  test 'SMTP authentication failures are sanitized and checks are throttled' do
    with_provider_stub(MailtrapConnection,:authenticate,->(*){raise Net::SMTPAuthenticationError,'mailtrap-test-password'}) do
      post "#{ROOT}/check",headers:@headers,as: :json
    end
    assert_response :ok
    assert_equal 'attention',response.parsed_body['status']
    assert_not_includes response.body,'mailtrap-test-password'
    post "#{ROOT}/check",headers:@headers,params:{lock_version:response.parsed_body['lock_version']},as: :json
    assert_response :too_many_requests
  end
  test 'SMTP probe requires verified STARTTLS and does not send a message' do
    transport=Object.new
    class << transport
      attr_accessor :open_timeout,:read_timeout,:context,:authentication
      def enable_starttls(context) = self.context=context
      def start(*args)
        self.authentication=args
        yield self
      end
    end
    with_provider_stub(Net::SMTP,:new,->(host,port){assert_equal 'sandbox.smtp.mailtrap.io',host;assert_equal 587,port;transport}) do
      assert MailtrapConnection.check[:success]
    end
    assert_equal OpenSSL::SSL::VERIFY_PEER,transport.context.verify_mode
    assert_equal :plain,transport.authentication.last
    assert_equal 4,transport.open_timeout
    assert_equal 6,transport.read_timeout
  end
  test 'SMTP settings prohibit arbitrary hosts and plaintext transport' do
    ENV['MAILTRAP_SMTP_HOST']='internal-service.example.test'
    assert_not MailtrapConnection.configured?
    ENV['MAILTRAP_SMTP_HOST']='live.smtp.mailtrap.io'
    assert_not MailtrapConnection.configured? # staging must remain isolated
    ENV['MAILTRAP_SMTP_HOST']='sandbox.smtp.mailtrap.io';ENV['MAILTRAP_SMTP_PORT']='465'
    assert_not MailtrapConnection.configured?
  end
end
