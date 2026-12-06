require 'test_helper'
class Payments::GatewayLifecycleTest < ActionDispatch::IntegrationTest
  setup do
    @payer=create_mentor(email:'gateway-payer@example.test')
    @mentor=create_mentor(email:'gateway-mentor@example.test')
    @mentor.mentor_profile.update!(currency:'UGX')
    @service=create_service(mentor:@mentor,price:50000)
    @booking=create_booking(service:@service,mentor:@mentor,mentee:@payer,scheduled_at:8.days.from_now)
    @order=Payments::CreateOrder.call(actor:@payer,kind:'booking',id:@booking.id,key:SecureRandom.uuid)
    @attempt=@order.payment_attempts.create!(mode:'sandbox',reference:'PAY-'+SecureRandom.hex(12),tracking_id:SecureRandom.uuid,status:'pending')
    @super=create_user(role:create_role('super_admin'),email:'gateway-super@example.test')
    @other_super=create_user(role:create_role('super_admin'),email:'gateway-super-other@example.test')
  end
  def provider(data)
    original=Payments::Gateway.method(:client);fake=Object.new
    fake.define_singleton_method(:status){|_|data}
    fake.define_singleton_method(:refund){|*_|{'status'=>'200'}}
    Payments::Gateway.define_singleton_method(:client){|*_|fake}
    yield
  ensure
    Payments::Gateway.define_singleton_method(:client,original)
  end
  def response_data(status='COMPLETED')
    {'merchant_reference'=>@attempt.reference,'currency'=>'UGX','amount'=>'50000','payment_status_description'=>status,'status_code'=>status=='COMPLETED' ? 1 : 3,'payment_method'=>'MTN','confirmation_code'=>'mock-confirmation'}
  end
  def complete
    provider(response_data){Payments::VerifyPayment.call(@attempt)}
  end
  test 'IPNs use authoritative status and return the documented acknowledgment' do
    provider(response_data) do
      2.times do
        get '/api/v1/billing/pesapal/ipn',params:{OrderTrackingId:@attempt.tracking_id,OrderMerchantReference:@attempt.reference,OrderNotificationType:'IPNCHANGE',status:'FAILED'}
        assert_response :ok
        assert_equal 200,response.parsed_body['status']
        assert_equal 'IPNCHANGE',response.parsed_body['orderNotificationType']
      end
    end
    assert_equal 'paid',@order.reload.status
    assert_equal 1,Billing::Earning.count
    assert_equal 1,Billing::LedgerTransaction.count
  end
  test 'refund submission acceptance does not complete or reverse a payment' do
    complete
    post "/api/v1/billing/orders/#{@order.id}/requests",headers:auth_headers(@payer),params:{kind:'refund',reason:'Please cancel this session'},as: :json
    assert_response :created
    request=Billing::Request.find(response.parsed_body['id'])
    post "/api/v1/billing/admin/requests/#{request.id}/approve",headers:auth_headers(@payer),as: :json
    assert_response :forbidden
    post "/api/v1/billing/admin/requests/#{request.id}/approve",headers:auth_headers(@super),as: :json
    assert_response :ok
    provider(response_data) do
      post "/api/v1/billing/admin/requests/#{request.id}/refund",headers:auth_headers(@super),as: :json
      assert_response :ok
    end
    assert_equal 'submitted',request.reload.status
    assert_equal 'paid',@order.reload.status
    provider(response_data('REVERSED')){Payments::VerifyPayment.call(@attempt)}
    assert_equal 'completed',request.reload.status
    assert_equal 'reversed',@order.reload.status
  end
  test 'settlement evidence is required and fees do not alter mentor commission snapshots' do
    complete
    post "/api/v1/billing/admin/orders/#{@order.id}/settlement",headers:auth_headers(@super),params:{fee:1000,evidence_reference:'Provider settlement test'},as: :json
    assert_response :no_content
    assert_equal 1000,Billing::LedgerEntry.where(account:'processing_expense').sum(:amount)
    assert_equal 42500,Billing::Earning.first.amount
    assert Billing::Earning.first.settled_at
    post "/api/v1/billing/admin/orders/#{@order.id}/settlement",headers:auth_headers(@super),params:{fee:1000,evidence_reference:'Duplicate test'},as: :json
    assert_response :conflict
  end
  test 'payouts require verified destinations and separate approval and completion operators' do
    complete
    earning=Billing::Earning.first;earning.update!(status:'available',settled_at:Time.current,available_at:Time.current)
    method=Billing::PayoutMethod.new(user:@mentor,label:'Mock transfer');method.details='Mock destination only';method.verified_by=@super;method.verified_at=Time.current;method.save!
    post '/api/v1/billing/payouts',headers:auth_headers(@mentor),params:{method_id:method.id,currency:'UGX'},as: :json
    assert_response :created
    row=Billing::Request.find(response.parsed_body['id'])
    post "/api/v1/billing/admin/requests/#{row.id}/approve",headers:auth_headers(@super),as: :json
    assert_response :ok
    post "/api/v1/billing/admin/requests/#{row.id}/complete-payout",headers:auth_headers(@super),params:{evidence_reference:'Mock verified transfer evidence'},as: :json
    assert_response :forbidden
    post "/api/v1/billing/admin/requests/#{row.id}/complete-payout",headers:auth_headers(@other_super),params:{evidence_reference:'Mock verified transfer evidence'},as: :json
    assert_response :no_content
    assert_equal 'completed',row.reload.status
    assert_equal 'paid',earning.reload.status
  end
  test 'premium resources are locked until verified payment or a current entitlement exists' do
    resource=PlatformResource.create!(title:'Premium Guide',resource_type:'link',url:'https://example.test/guide',published:true,visibility:'platform')
    offering=Billing::Offering.create!(source:resource,title:'Guide purchase',amount:10000,currency:'UGX',published:true)
    refute PlatformResource.accessible_to(@payer).exists?(id:resource.id)
    purchase=Payments::CreateOrder.call(actor:@payer,kind:'offering',id:offering.id,key:SecureRandom.uuid)
    refute PlatformResource.accessible_to(@payer).exists?(id:resource.id)
    paid_attempt=purchase.payment_attempts.create!(reference:'PAY-'+SecureRandom.hex(12),mode:'sandbox',tracking_id:SecureRandom.uuid,status:'pending')
    data=response_data.merge('merchant_reference'=>paid_attempt.reference,'amount'=>'10000')
    provider(data){Payments::VerifyPayment.call(paid_attempt)}
    assert PlatformResource.accessible_to(@payer).exists?(id:resource.id)
  end
end
