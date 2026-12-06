require 'test_helper'
class Payments::FinancialSystemTest < ActionDispatch::IntegrationTest
  setup do
    @payer=create_mentor(email:'billing-payer@example.test')
    @mentor=create_mentor(email:'billing-mentor@example.test')
    @mentor.mentor_profile.update!(currency:'UGX')
    @service=create_service(mentor:@mentor,price:50000)
    @booking=create_booking(service:@service,mentee:@payer,mentor:@mentor,scheduled_at:10.days.from_now)
    @admin=create_user(role:create_role('admin'),email:'billing-admin@example.test')
    @super=create_user(role:create_role('super_admin'),email:'billing-super@example.test')
    @key=SecureRandom.uuid
  end
  def order
    @order ||= Payments::CreateOrder.call(actor:@payer,kind:'booking',id:@booking.id,key:@key)
  end
  def attempt
    @attempt ||= order.payment_attempts.create!(reference:"PAY-#{SecureRandom.hex(12)}",mode:'sandbox',tracking_id:SecureRandom.uuid,status:'pending')
  end
  def status_data(status='COMPLETED',changes={})
    {'merchant_reference'=>attempt.reference,'amount'=>'50000','currency'=>'UGX','status_code'=>{'COMPLETED'=>1,'FAILED'=>2,'REVERSED'=>3,'INVALID'=>0}.fetch(status),'payment_status_description'=>status,'payment_method'=>'MTN','confirmation_code'=>'TEST-CONFIRM'}.merge(changes)
  end
  def verify(data=status_data)
    fake=Object.new;fake.define_singleton_method(:status){|_|data}
    original=Payments::Gateway.method(:client)
    Payments::Gateway.define_singleton_method(:client){|*_|fake}
    Payments::VerifyPayment.call(attempt)
  ensure
    Payments::Gateway.define_singleton_method(:client,original) if original
  end
  test 'exact minor unit money and immutable server pricing' do
    assert_equal 50000,Payments::Money.minor('50000','UGX')
    assert_equal 1099,Payments::Money.minor('10.99','USD')
    assert_raises(ArgumentError){Payments::Money.minor('0.1','UGX')}
    assert_equal 7500,order.commission_amount
    assert_equal 1500,order.commission_bps
    @service.update!(price:1)
    assert_equal 50000,order.reload.total
    assert_equal order.id,Payments::CreateOrder.call(actor:@payer,kind:'booking',id:@booking.id,key:@key).id
    assert_no_difference('Billing::Order.count'){post '/api/v1/billing/orders',headers:auth_headers(@payer),params:{kind:'booking',source_id:@booking.id,idempotency_key:@key,total:1,commission_bps:0},as: :json;assert_response :created}
    assert_equal 50000,response.parsed_body['total']
  end
  test 'verified payments post balanced ledger once and activate only the matching booking' do
    2.times{verify}
    assert_equal 'paid',order.reload.status
    assert_equal 'completed',@booking.reload.payment_status
    assert_equal 'pending',@booking.status
    assert_equal 1,Billing::LedgerTransaction.where(order:order,kind:'collection').count
    assert_equal 0,Billing::LedgerEntry.sum(:amount)
    assert_equal 42500,Billing::Earning.find_by!(order:order).amount
    assert_equal 1,order.documents.where(kind:'receipt').count
    assert_equal 1,EmailDelivery.where(event:'payment_confirmed',source_type:'Billing::Order',source_id:order.id).count
    pdf=Payments::DocumentPdf.render(order.receipt)
    assert pdf.start_with?('%PDF-1.4')
    assert_includes pdf,order.reference
  end
  test 'mismatched provider amount currency or merchant reference never activates a purchase' do
    [{'amount'=>'1'},{'currency'=>'USD'},{'merchant_reference'=>'wrong'}].each do |changes|
      assert_raises(Payments::Gateway::Unavailable){verify(status_data('COMPLETED',changes))}
      assert_equal 'pending',order.reload.status
      assert_empty order.ledger_transactions
    end
  end
  test 'reversals are idempotent and late successful notifications cannot reactivate access' do
    verify;verify(status_data('REVERSED'));verify(status_data('REVERSED'));verify
    assert_equal 'reversed',order.reload.status
    assert_equal 'reversed',Billing::Earning.find_by!(order:order).status
    assert_equal 0,Billing::LedgerEntry.sum(:amount)
    assert_equal 2,order.ledger_transactions.count
  end
  test 'minor and unverified payer relationships cannot create obligations' do
    @payer.profile.update!(birth_date:12.years.ago.to_date)
    assert_raises(Administration::Rejected){order}
    assert_equal 0,Billing::Order.count
    @payer.profile.update!(birth_date:30.years.ago.to_date)
    other=create_mentor(email:'billing-other@example.test')
    assert_raises(Administration::Rejected){Payments::Policy.payer!(@payer,other)}
    Billing::Authorization.create!(payer:@payer,beneficiary:other,verified_by:@super,relationship:'sponsor',expires_at:1.year.from_now,evidence_reference:'Verified agreement 1')
    assert_nothing_raised{Payments::Policy.payer!(@payer,other)}
  end
  test 'ordinary administrators and founders do not automatically receive finance permissions' do
    get '/api/v1/billing/admin',headers:auth_headers(@admin);assert_response :forbidden
    founder=create_user(role:create_role('founder'),email:'billing-founder@example.test')
    get '/api/v1/billing/admin',headers:auth_headers(founder);assert_response :forbidden
    get '/api/v1/billing/admin',headers:auth_headers(@super);assert_response :ok
  end
  test 'financial documents and orders are scoped to authorized users' do
    verify
    get "/api/v1/billing/orders/#{order.id}",headers:auth_headers(@mentor);assert_response :not_found
    get "/api/v1/billing/orders/#{order.id}/documents/#{order.receipt.id}",headers:auth_headers(@mentor);assert_response :not_found
    get "/api/v1/billing/orders/#{order.id}/documents/#{order.receipt.id}",headers:auth_headers(@payer);assert_response :ok
    assert_equal 'application/pdf',response.media_type
  end
  test 'published plan prices and entitlements activate only after verified payment' do
    plan=Billing::Plan.create!(name:'Test Plus',published:true,features:['premium_resources'])
    price=plan.prices.create!(amount:50000,currency:'UGX',months:1,effective_at:1.day.ago)
    @order=Payments::CreateOrder.call(actor:@payer,kind:'membership',id:price.id,key:SecureRandom.uuid)
    assert_empty Billing::Subscription.active
    verify
    subscription=Billing::Subscription.find_by!(order:@order)
    assert_equal ['premium_resources'],subscription.features
    assert Payments::Policy.entitled?(@payer,'premium_resources')
    plan.update!(features:['new_feature'])
    assert_equal ['premium_resources'],subscription.reload.features
  end
  test 'unbalanced postings are rejected and posted accounting data is immutable' do
    assert_raises(ArgumentError){Payments::Ledger.post!(reference:'bad',currency:'UGX',kind:'test',entries:[{account:'cash',amount:1},{account:'mentor_payable',amount:-2}])}
    verify
    entry=Billing::LedgerEntry.first
    assert_raises(ActiveRecord::ReadOnlyRecord){entry.update!(amount:999)}
    assert_raises(ActiveRecord::StatementInvalid) do
      Billing::Order.transaction(requires_new:true){Billing::Order.where(id:order.id).update_all(total:1)}
    end
  end
  test 'checkout callback identifiers alone never mark a payment complete' do
    get '/api/v1/billing/pesapal/ipn',params:{OrderTrackingId:SecureRandom.uuid,OrderMerchantReference:'PAY-'+SecureRandom.hex(12)}
    assert_response :not_found
    assert_equal 0,Billing::LedgerTransaction.count
  end
  test 'unpaid paid-session content stays locked while staff previews remain authorized' do
    get "/api/v1/bookings/#{@booking.id}/session-content",headers:auth_headers(@payer)
    assert_response :payment_required
    get "/api/v1/bookings/#{@booking.id}/session-content",headers:auth_headers(@mentor)
    assert_response :ok
    verify
    get "/api/v1/bookings/#{@booking.id}/session-content",headers:auth_headers(@payer)
    assert_response :ok
  end

end
