require 'test_helper'
require_relative '../../../support/integration_test_helpers'

class Api::V1::IntegrationConfigurationTest < ActionDispatch::IntegrationTest
  include IntegrationTestHelpers
  ROOT='/api/v1/admin/integrations'
  setup do
    @env=%w[APP_ENV MAILTRAP_SMTP_HOST MAILTRAP_SMTP_USERNAME MAILTRAP_SMTP_PASSWORD].to_h{|key|[key,ENV[key]]}
    ENV['APP_ENV']='staging'
    ENV['MAILTRAP_SMTP_HOST']='sandbox.smtp.mailtrap.io'
    ENV['MAILTRAP_SMTP_USERNAME']='environment-user'
    ENV['MAILTRAP_SMTP_PASSWORD']='environment-password'
    @super=create_user(role:create_role('super_admin'),email:'config-super@example.test')
    @admin=create_user(role:create_role('admin'),email:'config-admin@example.test')
    @smtp={smtp_host:'sandbox.smtp.mailtrap.io',smtp_port:'587',smtp_username:'dashboard-user',smtp_password:'dashboard-password',webhook_signing_secret:'dashboard-webhook-secret'}
  end
  teardown do
    @env.each{|key,value|ENV[key]=value}
  end
  def save_smtp(credentials=@smtp,version:nil,user:@super)
    patch "#{ROOT}/mailtrap",headers:auth_headers(user),params:{integration:{credentials:credentials,lock_version:version}},as: :json
  end
  test 'super admin saves encrypted credentials without exposing them in responses or logs' do
    save_smtp
    assert_response :ok
    row=PlatformIntegration.find_by!(provider_key:'mailtrap')
    assert_equal 'dashboard',response.parsed_body['management_mode']
    assert_equal 'dashboard-user',MailtrapConnection.settings[:user_name]
    assert_equal 'dashboard-password',MailtrapConnection.settings[:password]
    assert_equal 'dashboard-webhook-secret',MailtrapConnection.webhook_secret
    assert_not row.verified?
    assert_equal @smtp.stringify_keys,row.credentials
    @smtp.values_at(:smtp_username,:smtp_password,:webhook_signing_secret).each do |secret|
      refute_includes row.encrypted_credentials,secret
      refute_includes response.body,secret
      refute_includes IntegrationLog.all.to_json,secret
      refute_includes AdministrationAudit.all.to_json,secret
    end
    save_smtp({smtp_password:'rotated-password'},version:row.lock_version)
    assert_response :ok
    assert_equal 'rotated-password',MailtrapConnection.settings[:password]
    assert_equal 'dashboard-user',MailtrapConnection.settings[:user_name]
    save_smtp({smtp_password:'stale-password'},version:0)
    assert_response :conflict
    assert_equal 'rotated-password',MailtrapConnection.settings[:password]
  end
  test 'ordinary admins cannot change SMTP and invalid hosts or unsafe environments cannot be saved' do
    save_smtp(user:@admin);assert_response :forbidden
    save_smtp(@smtp.merge(smtp_host:'localhost'));assert_response :unprocessable_entity
    save_smtp(@smtp.merge(smtp_host:'live.smtp.mailtrap.io'));assert_response :unprocessable_entity
    save_smtp(@smtp.merge(smtp_password:"bad\npassword"));assert_response :unprocessable_entity
    assert_not PlatformIntegration.exists?(provider_key:'mailtrap')
  end
  test 'SMTP validation identifies environment and port mismatches without exposing secrets' do
    save_smtp(@smtp.merge(smtp_host:'live.smtp.mailtrap.io'))
    assert_response :unprocessable_entity
    assert_includes response.parsed_body['detail'],'requires sandbox.smtp.mailtrap.io'
    refute_includes response.body,@smtp[:smtp_password]
    save_smtp(@smtp.merge(smtp_port:'465'))
    assert_response :unprocessable_entity
    assert_includes response.parsed_body['detail'],'STARTTLS'
    save_smtp(@smtp.merge(smtp_port:'not-a-port'))
    assert_response :unprocessable_entity
    assert_includes response.parsed_body['detail'],'SMTP port must be a number'
    get ROOT,headers:auth_headers(@super),params:{q:'Mailtrap'}
    runtime=response.parsed_body['items'].first['runtime']
    assert_equal 'sandbox.smtp.mailtrap.io',runtime['required_smtp_host']
    assert_equal 'test',runtime['application_environment']
    assert runtime['username_present']
    assert runtime['password_present']
  end
  test 'SMTP host and port whitespace are normalized without changing secret values' do
    save_smtp(@smtp.merge(smtp_host:' SANDBOX.SMTP.MAILTRAP.IO ',smtp_port:' 587 '))
    assert_response :ok
    row=PlatformIntegration.find_by!(provider_key:'mailtrap')
    assert_equal 'sandbox.smtp.mailtrap.io',row.credentials['smtp_host']
    assert_equal '587',row.credentials['smtp_port']
    assert_equal 'sandbox',row.environment
    assert_equal @smtp[:smtp_password],row.credentials['smtp_password']
  end
  test 'connection check retains encrypted SMTP settings and authenticates without sending' do
    save_smtp
    row=PlatformIntegration.find_by!(provider_key:'mailtrap')
    calls=0
    with_provider_stub(MailtrapConnection,:authenticate,->(configuration){calls+=1;assert_equal 'dashboard-user',configuration[:user_name];true}) do
      post "#{ROOT}/mailtrap/check",headers:auth_headers(@super),params:{lock_version:row.lock_version},as: :json
    end
    assert_response :ok
    assert_equal 1,calls
    assert_equal 'active',response.parsed_body['status']
    assert_equal 'dashboard-password',row.reload.credentials['smtp_password']
    assert row.credentials['configuration_fingerprint']
  end
  test 'each message picks up saved SMTP changes without modifying global mailer settings or sending' do
    save_smtp
    delivery=EmailDelivery.record!(event:'test',recipient:@super.email,user:@super,key:'smtp-runtime-settings-test')
    with_provider_stub(Rails,:env,ActiveSupport::StringInquirer.new('development')) do
      message=CommunicationMailer.with(delivery_id:delivery.id).transactional.message
      assert_equal Mail::SMTP,message.delivery_method.class
      assert_equal 'dashboard-user',message.delivery_method.settings[:user_name]
      row=PlatformIntegration.find_by!(provider_key:'mailtrap')
      row.update!(credentials:row.credentials.merge('smtp_username'=>'updated-user'))
      second=CommunicationMailer.with(delivery_id:delivery.id).transactional.message
      assert_equal 'updated-user',second.delivery_method.settings[:user_name]
      assert_equal 'dashboard-user',message.delivery_method.settings[:user_name]
    end
  end
  test 'super admin registers custom metadata while custom providers cannot run arbitrary checks' do
    definition={provider_key:'school_tools',name:'School Tools',category:'productivity',label:'School tools',description:'School administration connector',docs_url:'https://example.test/docs',fields:[{key:'api_key',label:'API key',secret:true,required:true}]}
    post ROOT,headers:auth_headers(@admin),params:{definition:definition},as: :json
    assert_response :forbidden
    post ROOT,headers:auth_headers(@super),params:{definition:definition},as: :json
    assert_response :created
    assert response.parsed_body['custom']
    assert_not response.parsed_body['connector_available']
    patch "#{ROOT}/school_tools",headers:auth_headers(@super),params:{integration:{credentials:{api_key:'custom-secret'},environment:'live'}},as: :json
    assert_response :ok
    refute_includes response.body,'custom-secret'
    get ROOT,headers:auth_headers(@super),params:{q:'School Tools'}
    assert_equal ['school_tools'],response.parsed_body['items'].map{|row|row['key']}
    post "#{ROOT}/school_tools/check",headers:auth_headers(@super),params:{lock_version:0},as: :json
    assert_response :unprocessable_entity
    assert_not PlatformIntegration.find_by!(provider_key:'school_tools').verified?
    post ROOT,headers:auth_headers(@super),params:{definition:definition.merge(provider_key:'pesapal')},as: :json
    assert_response :unprocessable_entity
  end
  test 'payment provider writes require an adult finance operator and never call a provider for an underage account' do
    @super.create_profile!(birth_date:16.years.ago.to_date,phone_number:@super.phone_number,gender:'other',address:'Test address',city:'Kampala',country:'UG')
    assert_no_difference('PlatformIntegration.count') do
      patch "#{ROOT}/pesapal",headers:auth_headers(@super),params:{integration:{credentials:{consumer_key:'test',consumer_secret:'test'},environment:'sandbox'}},as: :json
      assert_response :forbidden
    end
  end
end
