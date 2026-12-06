require 'test_helper'
require_relative '../../../support/integration_test_helpers'
class Api::V1::EmailCommunicationsTest < ActionDispatch::IntegrationTest
  include ActiveJob::TestHelper
  include IntegrationTestHelpers
  setup do
    @user=create_user(email:'email-user@example.test')
    @super=create_user(email:'email-super@example.test',role:create_role('super_admin'))
    @admin=create_user(email:'email-admin@example.test',role:create_role('admin'))
    @original_webhook=ENV['MAILTRAP_WEBHOOK_SIGNING_SECRET']
    ENV['MAILTRAP_WEBHOOK_SIGNING_SECRET']='1234567890abcdef1234567890abcdef'
    ActionMailer::Base.deliveries.clear
    clear_enqueued_jobs
  end
  teardown { ENV['MAILTRAP_WEBHOOK_SIGNING_SECRET']=@original_webhook }
  def record(event='test',user=@user,key:SecureRandom.uuid,**options)
    EmailDelivery.record!(event:event,recipient:user.email,user:user,key:key,**options)
  end
  def webhook(delivery,event:'delivery',at:Time.current,event_id:SecureRandom.uuid,**changes)
    payload={'events'=>[{'event'=>event,'event_id'=>event_id,'timestamp'=>at.to_i,'message_id'=>'mailtrap-provider-id','sending_domain_name'=>'nishiohub.com','sending_stream'=>'transactional','email'=>delivery.recipient_email,'custom_variables'=>{'delivery_id'=>delivery.id.to_s,'delivery_reference'=>delivery.correlation_reference}}.merge(changes.stringify_keys)]}.to_json
    signature=OpenSSL::HMAC.hexdigest('SHA256',ENV.fetch('MAILTRAP_WEBHOOK_SIGNING_SECRET'),payload)
    perform_enqueued_jobs(only:MailtrapWebhookJob) do
      post '/api/v1/webhooks/mailtrap',params:payload,headers:{'Content-Type'=>'application/json','Mailtrap-Signature'=>signature}
    end
  end
  test 'all templates have contextual official identities HTML plain text and secure frontend links' do
    EmailCatalog::EVENTS.each do |event,(category,subject,_,_)|
      mail=CommunicationMailer.with(preview:event).preview.message
      assert_equal [MailIdentity.address(category)],mail.from
      assert_equal MailIdentity.name(category),mail[:from].display_names.first
      assert_equal [MailIdentity.reply_to(category)],mail.reply_to
      assert_equal [MailIdentity::INFO],mail.to
      assert_equal subject,mail.subject
      assert_includes mail.html_part.body.decoded,'https://nishiohub.com/images/nishioHub-logo.png'
      assert_includes mail.text_part.body.decoded,'https://nishiohub.com'
      assert_not_includes mail.encoded,'token='
    end
  end
  test 'delivery is idempotent and SMTP acceptance does not confirm recipient delivery' do
    delivery=record(key:'same-operation')
    assert_equal delivery.id,record(key:'same-operation').id
    2.times{EmailDeliveryJob.perform_now(delivery.id)}
    assert_equal 1,ActionMailer::Base.deliveries.size
    assert_equal 'sent',delivery.reload.status
    assert_nil delivery.delivered_at
    assert_equal 1,delivery.attempts
    assert_nil delivery.provider_message_id
    assert_equal [@user.email],ActionMailer::Base.deliveries.last.to
    assert_includes ActionMailer::Base.deliveries.last['X-MT-Custom-Variables'].value,delivery.correlation_reference
  end
  test 'rollback discards the outbox record and queues no delivery' do
    assert_no_difference('EmailDelivery.count') do
      EmailDelivery.transaction{record;raise ActiveRecord::Rollback}
    end
    assert_empty enqueued_jobs
  end
  test 'committed delivery queues only its identifier without email body or token' do
    delivery=record
    assert_enqueued_with(job:EmailDeliveryJob,args:[delivery.id])
    assert_not_includes delivery.attributes.keys,'body'
    assert_not_includes delivery.attributes.to_json,'token='
  end
  test 'temporary SMTP failure schedules retry but ambiguous timeout does not resend' do
    delivery=record
    failing=Object.new
    def failing.transactional = self
    def failing.deliver_now = raise(Net::SMTPServerBusy,'temporary')
    with_provider_stub(CommunicationMailer,:with,failing){EmailDeliveryJob.perform_now(delivery.id)}
    assert_equal 'deferred',delivery.reload.status
    assert_enqueued_jobs 2,only:EmailDeliveryJob
    ambiguous=record
    def failing.deliver_now = raise(Net::ReadTimeout,'uncertain')
    with_provider_stub(CommunicationMailer,:with,failing){EmailDeliveryJob.perform_now(ambiguous.id)}
    assert_equal 'uncertain',ambiguous.reload.status
    EmailDeliveryJob.perform_now(ambiguous.id)
    assert_equal 1,ambiguous.reload.attempts
  end
  test 'reset response is generic and tokens expire are purpose-bound single-use and revoke old sessions' do
    post '/api/v1/auth/forgot-password',params:{email:@user.email},as: :json
    assert_response :accepted
    detail=response.parsed_body
    post '/api/v1/auth/forgot-password',params:{email:'unknown@example.test'},as: :json
    assert_equal detail,response.parsed_body
    EmailDeliveryJob.perform_now(EmailDelivery.find_by!(user:@user,event:'password_reset').id)
    link=ActionMailer::Base.deliveries.last.text_part.body.decoded[/https:\/\/nishiohub.com\/reset-password\?token=\S+/]
    token=URI.decode_www_form(URI(link).query).to_h.fetch('token')
    assert_nil EmailToken.decode(token,purpose:'verification')
    assert_nil EmailToken.decode(EmailToken.encode(@user.email,exp:1.minute.ago,purpose:'password_reset',auth_version:@user.auth_version),purpose:'password_reset')
    old_headers=auth_headers(@user)
    payload={token:token,password:'ReplacementPass123',password_confirmation:'ReplacementPass123'}
    post '/api/v1/auth/reset-password',params:payload,as: :json
    assert_response :ok
    assert @user.reload.authenticate('ReplacementPass123')
    get '/api/v1/users/me',headers:old_headers
    assert_response :unauthorized
    post '/api/v1/auth/reset-password',params:payload,as: :json
    assert_response :unprocessable_entity
    assert EmailDelivery.exists?(user:@user,event:'password_changed')
  end
  test 'verification links go to the frontend and are never stored in delivery logs' do
    delivery=record('verification')
    mail=CommunicationMailer.with(delivery_id:delivery.id).transactional.message
    link=mail.text_part.body.decoded[/https:\/\/nishiohub.com\/verify-email\?token=\S+/]
    post '/api/v1/auth/verify-email',params:{token:URI.decode_www_form(URI(link).query).to_h.fetch('token')},as: :json
    assert_response :ok
    assert @user.reload.is_verified?
    assert_not_includes delivery.reload.attributes.to_json,'token='
  end
  test 'email address changes notify old and new mailbox with security identity' do
    old=@user.email
    @user.update!(email:'new-mail@example.test',auth_version:@user.auth_version+1)
    changes=EmailDelivery.where(user:@user,event:'email_changed')
    assert_equal [old,@user.email].sort,changes.pluck(:recipient_email).sort
    assert_equal [MailIdentity::SUPPORT],changes.pluck(:sender_email).uniq
  end
  test 'optional learner communication and marketing stay disabled without verified guardian consent' do
    @user.update!(is_verified:true)
    @user.create_email_preference!(topics:{'messages'=>true})
    delivery=record('notification')
    EmailDeliveryJob.perform_now(delivery.id)
    assert_equal 'suppressed',delivery.reload.status
    patch '/api/v1/me/email-preferences',headers:auth_headers(@user),params:{topics:{events:true}},as: :json
    assert_response :forbidden
    get '/api/v1/me/email-preferences',headers:auth_headers(@user)
    assert_equal false,response.parsed_body['optional_eligible']
    assert_equal true,response.parsed_body['essential_enabled']
  end
  test 'eligible staff opt in explicitly and cannot disable essential security emails or enable marketing' do
    @super.update!(is_verified:true)
    patch '/api/v1/me/email-preferences',headers:auth_headers(@super),params:{topics:{messages:true}},as: :json
    assert_response :ok
    delivery=record('notification',@super)
    EmailDeliveryJob.perform_now(delivery.id)
    assert_equal 'sent',delivery.reload.status
    patch '/api/v1/me/email-preferences',headers:auth_headers(@super),params:{topics:{messages:false}},as: :json
    assert_response :ok
    assert record('password_changed',@super).permitted?
    patch '/api/v1/me/email-preferences',headers:auth_headers(@super),params:{topics:{promotional:true}},as: :json
    assert_response :unprocessable_entity
  end
  test 'ordinary inquiries include the message in official inboxes while safeguarding stays private' do
    %w[general support partnership school safeguarding].each_with_index do |category,index|
      inquiry=PublicInquiry.create!(ip_digest:'test-ip-digest',name:'Visitor Example',email:"visitor#{index}@example.test",subject:'Private inquiry subject',message:'Sensitive information stays on the platform.',category:category)
      staff=EmailDelivery.find_by!(event:'inquiry_staff',source_type:'PublicInquiry',source_id:inquiry.id)
      ack=EmailDelivery.find_by!(event:'inquiry_received',source_type:'PublicInquiry',source_id:inquiry.id)
      assert_equal %w[support safeguarding].include?(category) ? MailIdentity::SUPPORT : MailIdentity::INFO,staff.recipient_email
      assert_equal inquiry.email,ack.recipient_email
      mail=CommunicationMailer.with(delivery_id:staff.id).transactional.message
      assert_equal [category=='safeguarding' ? MailIdentity::SUPPORT : inquiry.email],mail.reply_to
      if category=='safeguarding'
        assert_not_includes mail.encoded,inquiry.message
        assert_not_includes mail.encoded,inquiry.subject
      else
        assert_includes mail.text_part.body.decoded,inquiry.message
        assert_includes mail.text_part.body.decoded,inquiry.subject
      end
      acknowledgment=CommunicationMailer.with(delivery_id:ack.id).transactional.message
      assert_not_includes acknowledgment.encoded,inquiry.message
      assert_includes mail.text_part.body.decoded,inquiry.reference
    end
  end
  test 'safeguarding records are visible only to super admins' do
    inquiry=PublicInquiry.create!(ip_digest:'test-ip-digest',name:'Concern Reporter',email:'concern@example.test',subject:'Restricted safeguarding inquiry',message:'Sensitive report to authorized staff.',category:'safeguarding')
    get '/api/v1/admin/inquiries',headers:auth_headers(@admin)
    assert_response :ok
    assert_not_includes response.body,inquiry.reference
    patch "/api/v1/admin/inquiries/#{inquiry.id}",headers:auth_headers(@admin),params:{reviewed:true},as: :json
    assert_response :not_found
    get '/api/v1/admin/inquiries',headers:auth_headers(@super)
    assert_includes response.body,inquiry.reference
  end
  test 'webhooks require raw HMAC and valid correlation before confirming delivery' do
    delivery=record
    EmailDeliveryJob.perform_now(delivery.id)
    post '/api/v1/webhooks/mailtrap',params:{events:[]},as: :json
    assert_response :unauthorized
    webhook(delivery,custom_variables:{delivery_id:delivery.id.to_s,delivery_reference:'invalid'})
    assert_response :ok
    assert_equal 'sent',delivery.reload.status
    webhook(delivery)
    assert_response :ok
    assert_equal 'delivered',delivery.reload.status
    assert_equal 'mailtrap-provider-id',delivery.provider_message_id
    assert delivery.delivered_at
  end
  test 'duplicate and out of order events never revive bounced or complained emails' do
    delivery=record
    EmailDeliveryJob.perform_now(delivery.id)
    id=SecureRandom.uuid
    2.times{webhook(delivery,event:'bounce',event_id:id)}
    assert_equal 1,EmailWebhookEvent.where(event_id:id).count
    webhook(delivery,event:'delivery',at:1.minute.ago)
    assert_equal 'bounced',delivery.reload.status
    assert_not record.permitted?
    webhook(delivery,event:'spam')
    webhook(delivery,event:'delivery')
    assert_equal 'complained',delivery.reload.status
  end
  test 'communications management denies other roles and exposes no credentials or tokens' do
    get '/api/v1/admin/communications'
    assert_response :unauthorized
    [@user,@admin].each do |user|
      get '/api/v1/admin/communications',headers:auth_headers(user)
      assert_response :forbidden
    end
    get '/api/v1/admin/communications',headers:auth_headers(@super)
    assert_response :ok
    assert_equal 'Mailtrap',response.parsed_body.dig('configuration','provider')
    assert_not_includes response.body,'SMTP_PASSWORD'
    assert_not_includes response.body,'token='
    get '/api/v1/admin/communications/templates/password_reset',headers:auth_headers(@super)
    assert_response :ok
    assert_not_includes response.body,'token='
  end
  test 'test email ignores arbitrary recipients and is rate limited' do
    3.times do
      post '/api/v1/admin/communications/test',headers:auth_headers(@super),params:{recipient:'attacker@example.test'},as: :json
      assert_response :accepted
    end
    assert_equal [@super.email],EmailDelivery.where(event:'test').pluck(:recipient_email).uniq
    post '/api/v1/admin/communications/test',headers:auth_headers(@super),as: :json
    assert_response :too_many_requests
  end
  test 'retry only allows safely failed deliveries within attempt limit' do
    delivery=record
    delivery.update!(status:'failed',attempts:1)
    post "/api/v1/admin/communications/#{delivery.id}/retry",headers:auth_headers(@super)
    assert_response :accepted
    assert_equal 'queued',delivery.reload.status
    post "/api/v1/admin/communications/#{delivery.id}/retry",headers:auth_headers(@super)
    assert_response :conflict
    delivery.update!(status:'uncertain')
    post "/api/v1/admin/communications/#{delivery.id}/retry",headers:auth_headers(@super)
    assert_response :conflict
  end
  test 'provider-deferred accepted messages and exhausted attempts cannot be resent' do
    delivery=record
    EmailDeliveryJob.perform_now(delivery.id)
    delivery.update!(status:'deferred')
    EmailDeliveryJob.perform_now(delivery.id)
    assert_equal 1,ActionMailer::Base.deliveries.size
    post "/api/v1/admin/communications/#{delivery.id}/retry",headers:auth_headers(@super)
    assert_response :conflict
    exhausted=record
    exhausted.update!(attempts:5)
    EmailDeliveryJob.perform_now(exhausted.id)
    assert_equal 'failed',exhausted.reload.status
    assert_equal 1,ActionMailer::Base.deliveries.size
  end
  test 'read private message notifications are suppressed and private content never enters email' do
    @super.update!(is_verified:true)
    @super.create_email_preference!(topics:{'messages'=>true})
    notification=Notification.create!(user:@super,source_key:'chat-message-9999',title:'Private sender name',message:'Private conversation body',category:'mentorship',topic:'mentorship',icon:'users',href:'/messages')
    delivery=EmailDelivery.find_by!(source_type:'Notification',source_id:notification.id)
    assert_equal 'general',delivery.category
    mail=CommunicationMailer.with(delivery_id:delivery.id).transactional.message
    assert_not_includes mail.encoded,notification.title
    assert_not_includes mail.encoded,notification.message
    notification.update!(read:true)
    EmailDeliveryJob.perform_now(delivery.id)
    assert_equal 'suppressed',delivery.reload.status
  end
  test 'authenticated resend targets only the current account and exposes verification state' do
    get '/api/v1/me/settings',headers:auth_headers(@user)
    assert_response :ok
    assert_equal false,response.parsed_body.dig('user','is_verified')
    post '/api/v1/auth/resend-verification',headers:auth_headers(@user),params:{email:'different@example.test'},as: :json
    assert_response :ok
    delivery=EmailDelivery.find_by!(event:'verification',user:@user)
    assert_equal @user.email,delivery.recipient_email
    assert_not EmailDelivery.exists?(event:'verification',recipient_email:'different@example.test')
  end
  test 'achievement mail honors opt in and transactional notifications do not send duplicate emails' do
    @super.update!(is_verified:true)
    @super.create_email_preference!(topics:{'achievements'=>false})
    assert_not record('achievement',@super).permitted?
    @super.email_preference.update!(topics:{'achievements'=>true})
    assert record('achievement',@super).permitted?
    before=EmailDelivery.count
    Notification.create!(user:@super,source_key:'booking-123-confirmed',title:'Session confirmed',message:'Open your session.',category:'mentorship',topic:'mentorship',icon:'calendar',href:'/bookings')
    assert_equal before,EmailDelivery.count
  end
  test 'a transport timeout cannot overwrite an already confirmed delivery callback' do
    delivery=record
    transport=Object.new
    transport.define_singleton_method(:transactional){self}
    transport.define_singleton_method(:deliver_now) do
      EmailDelivery.where(id:delivery.id).update_all(status:'delivered',delivered_at:Time.current)
      raise Net::ReadTimeout
    end
    with_provider_stub(CommunicationMailer,:with,transport){EmailDeliveryJob.perform_now(delivery.id)}
    assert_equal 'delivered',delivery.reload.status
  end
  test 'header injection and unofficial senders fail validation' do
    delivery=record
    assert_not delivery.update(sender_email:'notifications@nishiohub.com')
    assert_not delivery.update(sender_name:"Bad\r\nBcc: stolen@example.test")
    assert_not delivery.update(recipient_email:"victim@example.test\nother@example.test")
  end
end
