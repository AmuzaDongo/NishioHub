require 'test_helper'
require_relative '../../../support/integration_test_helpers'
class Api::V1::PublicInquiriesControllerTest < ActionDispatch::IntegrationTest
  include IntegrationTestHelpers
  setup do
    SystemSetting.current.update!(values:SystemSetting::DEFAULTS)
    @admin=create_user(role:create_role('admin'),email:'contact-admin@example.test')
    @learner=create_mentee
    @payload={name:'School Coordinator',email:'COORDINATOR@example.test',subject:'School partnership request',category:'partnership',message:'We would like to discuss a mentorship program for our school.'}
  end
  test 'anonymous request persists yields reference and alerts authorized staff without sending email' do
    before_emails=ActionMailer::Base.deliveries.size
    assert_difference('PublicInquiry.count',1) do
      post '/api/v1/platform/inquiries',params:{inquiry:@payload.merge(reviewed:true)},as: :json
      assert_response :created
    end
    inquiry=PublicInquiry.last
    assert_equal inquiry.reference,response.parsed_body['reference']
    assert_equal 'coordinator@example.test',inquiry.email
    assert_not inquiry.reviewed
    assert_not_equal '127.0.0.1',inquiry.ip_digest
    assert_equal before_emails,ActionMailer::Base.deliveries.size
    assert Notification.exists?(user:@admin,source_key:"public-inquiry-#{inquiry.id}")
    assert_not_includes response.body,@payload[:message]
  end
  test 'validation and atomic IP throttle prevent invalid or excessive submissions' do
    post '/api/v1/platform/inquiries',params:{inquiry:@payload.merge(email:'bad',message:'short')},as: :json
    assert_response :unprocessable_entity
    assert_equal 0,PublicInquiry.count
    5.times do
      post '/api/v1/platform/inquiries',params:{inquiry:@payload},as: :json
      assert_response :created
    end
    assert_no_difference('PublicInquiry.count') do
      post '/api/v1/platform/inquiries',params:{inquiry:@payload},as: :json
      assert_response :too_many_requests
    end
  end
  test 'contact phone is optional normalized and visible only in the authorized inbox' do
    post '/api/v1/platform/inquiries',params:{inquiry:@payload.merge(phone_number:'0772 345 678')},as: :json
    assert_response :created
    inquiry=PublicInquiry.last
    assert_equal '+256772345678',inquiry.phone_number
    assert_not_includes response.body,inquiry.phone_number
    get '/api/v1/admin/inquiries',headers:auth_headers(@admin)
    assert_response :ok
    assert_equal inquiry.phone_number,response.parsed_body['items'].find{|item|item['id']==inquiry.id}['phone_number']
    post '/api/v1/platform/inquiries',params:{inquiry:@payload.merge(phone_number:'')},as: :json
    assert_response :created
    assert_equal '',PublicInquiry.last.phone_number
  end
  test 'invalid phone numbers and whitespace-only messages are rejected' do
    ['not-a-phone','+25677234'].each do |phone|
      assert_no_difference('PublicInquiry.count') do
        post '/api/v1/platform/inquiries',params:{inquiry:@payload.merge(phone_number:phone)},as: :json
        assert_response :unprocessable_entity
      end
    end
    post '/api/v1/platform/inquiries',params:{inquiry:@payload.merge(message:' '*20)},as: :json
    assert_response :unprocessable_entity
  end
  test 'program and event questions route to the right contextual email identity' do
    %w[programs events].each do |category|
      post '/api/v1/platform/inquiries',params:{inquiry:@payload.merge(category:category)},as: :json
      assert_response :created
      inquiry=PublicInquiry.last
      delivery=EmailDelivery.find_by!(source_type:'PublicInquiry',source_id:inquiry.id,event:'inquiry_staff')
      assert_equal category,delivery.category
      assert_equal 'info@nishiohub.com',delivery.recipient_email
    end
  end
  test 'malformed inquiry payloads and spam honeypots fail without creating inquiries' do
    [[], 'unexpected', @payload.merge(website:'https://spam.example.test')].each do |payload|
      assert_no_difference('PublicInquiry.count') do
        post '/api/v1/platform/inquiries',params:{inquiry:payload},as: :json
        assert_includes [400,422],response.status
      end
    end
  end
  test 'contact messages are saved and emailed directly to the official inbox with safe reply to' do
    ActionMailer::Base.deliveries.clear
    message='Please help with enrollment. <img src=x onerror="alert(1)">'
    post '/api/v1/platform/inquiries',params:{inquiry:@payload.merge(category:'support',message:message,phone_number:'0772 345 678')},as: :json
    assert_response :created
    inquiry=PublicInquiry.find_by!(reference:response.parsed_body['reference'])
    delivery=EmailDelivery.find_by!(source_type:'PublicInquiry',source_id:inquiry.id,event:'inquiry_staff')
    2.times{EmailDeliveryJob.perform_now(delivery.id)}
    assert_equal 1,ActionMailer::Base.deliveries.size
    mail=ActionMailer::Base.deliveries.last
    assert_equal ['support@nishiohub.com'],mail.to
    assert_equal ['support@nishiohub.com'],mail.from
    assert_equal [inquiry.email],mail.reply_to
    assert_includes mail.text_part.body.decoded,inquiry.message
    assert_includes mail.text_part.body.decoded,inquiry.phone_number
    assert_includes mail.text_part.body.decoded,inquiry.reference
    assert_includes mail.html_part.body.decoded,'&lt;img'
    assert_not_includes mail.html_part.body.decoded,'<img src=x'
    assert_equal message,inquiry.reload.message
    assert_equal 'sent',delivery.reload.status
  end
  test 'failed email delivery preserves the saved contact inquiry for review and retry' do
    post '/api/v1/platform/inquiries',params:{inquiry:@payload},as: :json
    assert_response :created
    reference=response.parsed_body['reference']
    inquiry=PublicInquiry.find_by!(reference:reference)
    delivery=EmailDelivery.find_by!(source_type:'PublicInquiry',source_id:inquiry.id,event:'inquiry_staff')
    transport=Object.new
    def transport.transactional = self
    def transport.deliver_now = raise(Net::SMTPAuthenticationError,'Delivery rejected')
    with_provider_stub(CommunicationMailer,:with,transport){EmailDeliveryJob.perform_now(delivery.id)}
    assert_equal 'failed',delivery.reload.status
    assert_equal @payload[:message],PublicInquiry.find_by!(reference:reference).message
    assert_not inquiry.reload.reviewed
  end
  test 'request inbox and review require administrative system permission' do
    post '/api/v1/platform/inquiries',params:{inquiry:@payload},as: :json
    inquiry=PublicInquiry.last
    get '/api/v1/admin/inquiries'
    assert_response :unauthorized
    get '/api/v1/admin/inquiries',headers:auth_headers(@learner)
    assert_response :forbidden
    get '/api/v1/admin/inquiries',headers:auth_headers(@admin)
    assert_response :ok
    assert_equal inquiry.id,response.parsed_body['items'].first['id']
    assert_not_includes response.body,'ip_digest'
    patch "/api/v1/admin/inquiries/#{inquiry.id}",headers:auth_headers(@admin),params:{reviewed:true},as: :json
    assert_response :no_content
    assert inquiry.reload.reviewed
    @admin.role.update!(permissions:['dashboard.read'])
    get '/api/v1/admin/inquiries',headers:auth_headers(@admin)
    assert_response :forbidden
  end
end
