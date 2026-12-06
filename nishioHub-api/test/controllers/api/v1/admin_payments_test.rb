require 'test_helper'

class Api::V1::AdminPaymentsTest < ActionDispatch::IntegrationTest
  ROOT = '/api/v1/billing/admin/payments'
  setup do
    @super = create_user(role: create_role('super_admin'), email: 'payments-super@example.test')
    @admin = create_user(role: create_role('admin'), email: 'payments-admin@example.test')
    @payer = create_mentor(email: 'payments-customer@example.test')
    plan = Billing::Plan.create!(name: 'Payments Test Plan', published: true)
    price = plan.prices.create!(amount: 10000, currency: 'UGX', months: 1, effective_at: 1.day.ago)
    @order = Payments::CreateOrder.call(actor: @payer, kind: 'membership', id: price.id, key: SecureRandom.uuid)
    @order.update!(status: 'paid', paid_at: Time.current)
    @attempt = @order.payment_attempts.create!(reference: "PAY-#{SecureRandom.hex(12)}", mode: 'production', status: 'completed', payment_method: 'MTN', verified_at: Time.current)
    Payments::Ledger.post!(reference: "payment-test-#{@order.id}", currency: 'UGX', kind: 'payment', order: @order,
      entries: [{account: 'gateway_receivable', amount: 10000}, {account: 'platform_revenue', amount: -10000}])
  end
  def dashboard(**params)
    get ROOT, headers: auth_headers(@super), params: {currency: 'UGX', mode: 'production'}.merge(params)
  end
  test 'finance read is required and does not grant approval powers' do
    get ROOT
    assert_response :unauthorized
    get ROOT, headers: auth_headers(@admin)
    assert_response :forbidden
    @admin.role.update!(permissions: ['finance.read'])
    get ROOT, headers: auth_headers(@admin)
    assert_response :ok
    assert_not response.parsed_body.dig('capabilities', 'approve')
  end
  test 'dashboard uses verified orders once and posted revenue' do
    @order.payment_attempts.create!(reference: "PAY-#{SecureRandom.hex(12)}", mode: 'production', status: 'failed', payment_method: 'MTN')
    dashboard
    assert_response :ok
    data = response.parsed_body
    assert_equal 10000, data.dig('stats', 'collections')
    assert_equal 10000, data.dig('stats', 'revenue')
    assert_equal 1, data.dig('stats', 'successful')
    assert_equal 1, data.dig('stats', 'failed')
    assert_equal 10000, data['trend'].sum { |row| row['amount'] }
    assert_equal [{'name'=>'MTN', 'count'=>2}], data['methods']
    refute_includes response.body, 'confirmation_code'
    refute_includes response.body, 'checkout_url'
  end
  test 'search method status dates and environment filter records and summaries' do
    @order.payment_attempts.create!(reference: "PAY-#{SecureRandom.hex(12)}", mode: 'sandbox', status: 'failed', payment_method: 'Card')
    dashboard(q: @payer.email, method: 'MTN', status: 'completed', from: Date.current.iso8601, to: Date.current.iso8601, per_page: 5)
    assert_response :ok
    assert_equal [@attempt.id], response.parsed_body['items'].map { |row| row['id'] }
    assert_equal 5, response.parsed_body.dig('meta', 'per_page')
    dashboard(mode: 'sandbox')
    assert_equal 1, response.parsed_body.dig('stats', 'failed')
    assert_equal 0, response.parsed_body.dig('stats', 'collections')
    dashboard(currency: 'USD')
    assert_equal 0, response.parsed_body.dig('meta', 'total')
    dashboard(q: 'no matching payment')
    assert_equal 0, response.parsed_body.dig('stats', 'total')
  end
  test 'invalid dates and currencies have actionable validation errors' do
    dashboard(from: 'invalid'); assert_response :unprocessable_entity
    dashboard(from: '2026-12-02', to: '2026-01-01'); assert_response :unprocessable_entity
    dashboard(currency: 'INVALID'); assert_response :unprocessable_entity
  end
  test 'export applies the same filters and escapes spreadsheet formulas' do
    @payer.update!(full_name: '=UNTRUSTED()')
    get "#{ROOT}/export", headers: auth_headers(@super), params: {method: 'MTN', mode: 'production', currency: 'UGX'}
    assert_response :ok
    rows = CSV.parse(response.body)
    assert_equal 2, rows.length
    assert_equal "'=UNTRUSTED()", rows.last[2]
    assert_equal @attempt.reference, rows.last[0]
    get "#{ROOT}/export", headers: auth_headers(@super), params: {method: 'missing'}
    assert_equal 1, CSV.parse(response.body).length
  end
  test 'settlement rejects a currency mismatch without posting ledger entries' do
    assert_no_difference('Billing::LedgerTransaction.count') do
      post "/api/v1/billing/admin/orders/#{@order.id}/settlement", headers: auth_headers(@super), params: {fee: 0, currency: 'USD', evidence_reference: 'statement-123'}, as: :json
      assert_response :unprocessable_entity
    end
  end
end
