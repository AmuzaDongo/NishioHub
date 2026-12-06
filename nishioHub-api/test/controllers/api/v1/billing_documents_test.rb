require 'test_helper'
class Api::V1::BillingDocumentsTest < ActionDispatch::IntegrationTest
  setup do
    @payer = create_mentor(email: 'invoice-payer@example.test')
    @stranger = create_mentor(email: 'invoice-stranger@example.test')
    @super = create_user(role: create_role('super_admin'), email: 'invoice-super@example.test')
    @admin = create_user(role: create_role('admin'), email: 'invoice-admin@example.test')
    @plan = Billing::Plan.create!(name: 'NishioHub Plus Membership', published: true, features: ['premium_resources'],
      presentation: {subtitle: 'Learning and career tools', feature_labels: {premium_resources: 'Premium learning resources'}})
    price = @plan.prices.create!(amount: 10000, currency: 'UGX', months: 1, effective_at: 1.day.ago)
    @order = Payments::CreateOrder.call(actor: @payer, kind: 'membership', id: price.id, key: SecureRandom.uuid)
    @invoice = @order.documents.find_by!(kind: 'invoice')
    @path = "/api/v1/billing/orders/#{@order.id}/invoices/#{@invoice.id}"
  end

  test 'only order participants and staff with finance read may view or download documents' do
    get @path; assert_response :unauthorized
    get @path, headers: auth_headers(@stranger); assert_response :not_found
    get "#{@path}/pdf", headers: auth_headers(@stranger); assert_response :not_found
    get @path, headers: auth_headers(@admin); assert_response :not_found
    get @path, headers: auth_headers(@super); assert_response :ok
    assert_not response.parsed_body['can_pay']
    @admin.role.update!(permissions: ['finance.read'])
    get @path, headers: auth_headers(@admin); assert_response :ok
    assert_not response.parsed_body['can_pay']
    get @path, headers: auth_headers(@payer); assert_response :ok
    assert response.parsed_body['can_pay']
    assert_includes response.headers['Cache-Control'], 'no-store'
  end

  test 'invoice uses real totals expiry and immutable issued identities' do
    original_name = @payer.full_name
    original_organization = @invoice.snapshot.dig('issuer', 'name')
    @payer.update!(full_name: 'Changed customer name')
    @plan.update!(name: 'Changed plan title')
    setting = SystemSetting.current
    setting.update!(values: setting.values.merge('organization_name' => 'Changed issuer'))
    get @path, headers: auth_headers(@payer)
    assert_response :ok
    data = response.parsed_body
    assert_equal original_name, data.dig('customer', 'name')
    assert_equal original_organization, data.dig('issuer', 'name')
    assert_equal 'NishioHub Plus Membership', data['title']
    assert_equal ['Premium learning resources'], data['features']
    assert_equal 10000, data['subtotal']
    assert_equal 10000, data['total']
    assert_equal 0, data['tax']
    assert_equal @order.expires_at.iso8601, data['due_at']
    assert_equal 1, data['items'].size
    assert_nil data['items'].first['period_start']
    refute_includes response.body, 'checkout_url":"https://pay.pesapal'
  end

  test 'payment state and subscription dates are live and expiry disables payment' do
    @order.update!(expires_at: 1.minute.ago)
    get @path, headers: auth_headers(@payer)
    assert_equal 'Expired', response.parsed_body['status']
    assert_not response.parsed_body['can_pay']
    @order.update!(status: 'paid', paid_at: Time.current)
    Billing::Subscription.create!(payer: @payer, beneficiary: @payer, plan: @plan, price: @order.source, order: @order,
      starts_at: 2.days.from_now, ends_at: 1.month.from_now, features: @plan.features)
    get @path, headers: auth_headers(@payer)
    assert_equal 'Paid', response.parsed_body['status']
    assert_not response.parsed_body['can_pay']
    assert_equal @order.paid_at.iso8601, response.parsed_body['paid_at']
    assert response.parsed_body['items'].first['period_start']
    @order.update!(status: 'reversed')
    get @path, headers: auth_headers(@payer)
    assert_equal 'Reversed', response.parsed_body['status']
  end

  test 'a payer whose eligibility changed can still read invoices without being offered payment' do
    @payer.profile.update!(birth_date: 15.years.ago.to_date)
    get @path, headers: auth_headers(@payer)
    assert_response :ok
    assert_not response.parsed_body['can_pay']
  end

  test 'styled PDF contains real totals contact information and a safe authenticated invoice link' do
    get "#{@path}/pdf", headers: auth_headers(@payer)
    assert_response :ok
    assert_equal 'application/pdf', response.media_type
    assert response.body.start_with?('%PDF-1.4')
    assert_includes response.body, @invoice.reference
    assert_includes response.body, 'UGX 10,000'
    assert_includes response.body, @payer.email
    assert_includes response.body, '/Subtype /Link'
    assert_includes response.body, MailIdentity.url("/billing/orders/#{@order.id}/invoices/#{@invoice.id}")
    assert_includes response.body, '/Subtype /Image'
    assert_includes response.body, '/Logo 8 0 R'
    assert_includes response.body, 'Scan to view'
    assert_includes response.body, 'not a certified tax invoice'
    refute_includes response.body, 'confirmation_code'
  end

  test 'QR encodes the authenticated invoice URL with a four-module quiet zone' do
    get @path, headers: auth_headers(@payer)
    qr = response.parsed_body['qr']
    url = MailIdentity.url("/billing/orders/#{@order.id}/invoices/#{@invoice.id}")
    assert_equal url, qr['url']
    assert_equal RQRCode::QRCode.new(url,level: :m).modules, qr['modules']
    assert_equal 4, qr['quiet_zone']
    refute_includes url, 'token'
    refute_includes url, 'pesapal'
  end

  test 'uploaded logo is embedded and corrupt logos fall back to the bundled brand' do
    setting = SystemSetting.current
    png = ChunkyPNG::Image.new(24,12,ChunkyPNG::Color::WHITE).to_blob
    setting.logo.attach(io: StringIO.new(png),filename:'brand.png',content_type:'image/png')
    get "#{@path}/pdf", headers: auth_headers(@payer)
    assert_response :ok
    assert_includes response.body, '/Width 24 /Height 12'
    setting.logo.attach(io: StringIO.new('invalid image'),filename:'brand.png',content_type:'image/png',identify:false)
    get "#{@path}/pdf", headers: auth_headers(@payer)
    assert_response :ok
    assert_includes response.body, '/Width 880 /Height 240'
  end

  test 'JPEG and WebP uploaded logos are converted for embedding' do
    png = ChunkyPNG::Image.new(24,12,ChunkyPNG::Color::WHITE).to_blob
    %w[jpeg webp].each do |format|
      image, _error, status = Open3.capture3('convert','png:-',"#{format}:-",stdin_data:png,binmode:true)
      assert status.success?
      SystemSetting.current.logo.attach(io:StringIO.new(image),filename:"logo.#{format}",content_type:"image/#{format}",identify:false)
      get "#{@path}/pdf", headers:auth_headers(@payer)
      assert_response :ok
      assert_includes response.body, '/Width 24 /Height 12'
    end
  end

  test 'a document from another order cannot be substituted into the URL' do
    other_order = Payments::CreateOrder.call(actor: @payer, kind: 'membership', id: @order.source_id, key: SecureRandom.uuid)
    other = other_order.documents.find_by!(kind: 'invoice')
    get "/api/v1/billing/orders/#{@order.id}/invoices/#{other.id}", headers: auth_headers(@payer)
    assert_response :not_found
  end
end
