require 'csv'

class Api::V1::Billing::PaymentsController < ApplicationController
  before_action :authenticate_user!
  before_action { Payments::Policy.authorize!(current_user) }
  before_action { response.headers['Cache-Control'] = 'private, no-store' }

  def index
    scope = filtered
    page = [params[:page].to_i, 1].max
    size = params[:per_page].to_i.in?([5, 10, 20, 50]) ? params[:per_page].to_i : 10
    completed = scope.where(status: 'completed').where.not(verified_at: nil)
    paid_orders = Billing::Order.where(id: completed.select(:order_id), status: 'paid')
    ledger = Billing::LedgerEntry.joins(:ledger_transaction).where(billing_ledger_transactions: {order_id: paid_orders.select(:id)})
    render json: {
      items: scope.includes(order: [:payer, :documents]).order(created_at: :desc, id: :desc).offset((page - 1) * size).limit(size).map { |row| serialize(row) },
      meta: {total: scope.count, page: page, per_page: size},
      stats: {collections: paid_orders.sum(:total), revenue: -ledger.where(account: 'platform_revenue').sum(:amount),
              mentor_earnings: -ledger.where(account: 'mentor_payable').sum(:amount), successful: completed.count,
              failed: scope.where(status: %w[failed invalid]).count, total: scope.count},
      trend: paid_orders.where.not(paid_at: nil).group(Arel.sql('DATE(billing_orders.paid_at)')).sum(:total).map { |day, amount| {date: day.iso8601, amount: amount} }.sort_by { |row| row[:date] },
      methods: scope.group(:payment_method).count.map { |method, count| {name: method.presence || 'Unspecified', count: count} },
      filters: {categories: Billing::Order.distinct.order(:category).pluck(:category), methods: Billing::PaymentAttempt.where.not(payment_method: [nil, '']).distinct.order(:payment_method).pluck(:payment_method)},
      currency: currency,
      capabilities: {approve: current_user.management_permission?('finance.approve')}
    }
  rescue Date::Error
    raise Administration::Rejected.new('Choose valid dates', :unprocessable_entity)
  end

  def export
    scope = filtered.order(created_at: :desc, id: :desc)
    raise Administration::Rejected.new('Narrow the filters to export at most 10,000 payments', :unprocessable_entity) if scope.count > 10_000
    csv = CSV.generate do |file|
      file << %w[Transaction Order Customer Email Service Currency AmountMinorUnits Method Status Mode Created Verified]
      scope.includes(order: :payer).each do |row|
        order = row.order
        file << [row.reference, order.reference, order.payer.full_name, order.payer.email, order.title, order.currency, order.total,
                 row.payment_method, row.status, row.mode, row.created_at.iso8601, row.verified_at&.iso8601].map { |value| csv_cell(value) }
      end
    end
    Payments::Policy.audit(current_user, 'payments.exported', current_user, {count: scope.count})
    send_data csv, type: 'text/csv', filename: 'nishiohub-payments.csv'
  rescue Date::Error
    raise Administration::Rejected.new('Choose valid dates', :unprocessable_entity)
  end

  private

  def currency
    value = params[:currency].presence || 'UGX'
    raise Administration::Rejected.new('Choose a supported currency', :unprocessable_entity) unless value.in?(Payments::Money::CURRENCIES)
    value
  end

  def filtered
    scope = Billing::PaymentAttempt.joins(order: :payer).where(billing_orders: {currency: currency})
    scope = scope.where(status: params[:status]) if params[:status].present?
    scope = scope.where(payment_method: params[:method]) if params[:method].present?
    scope = scope.where(billing_orders: {category: params[:category]}) if params[:category].present?
    scope = scope.where(mode: params[:mode]) if params[:mode].present?
    scope = scope.where('billing_payment_attempts.created_at >= ?', Date.iso8601(params[:from]).beginning_of_day) if params[:from].present?
    scope = scope.where('billing_payment_attempts.created_at <= ?', Date.iso8601(params[:to]).end_of_day) if params[:to].present?
    if params[:from].present? && params[:to].present? && Date.iso8601(params[:from]) > Date.iso8601(params[:to])
      raise Administration::Rejected.new('The end date must follow the start date', :unprocessable_entity)
    end
    if params[:q].present?
      q = "%#{Billing::Order.sanitize_sql_like(params[:q].to_s.first(150))}%"
      scope = scope.where('billing_payment_attempts.reference ILIKE :q OR billing_orders.reference ILIKE :q OR billing_orders.title ILIKE :q OR users.full_name ILIKE :q OR users.email ILIKE :q', q: q)
    end
    scope
  end

  def serialize(row)
    order = row.order
    {id: row.id, reference: row.reference, status: row.status, method: row.payment_method, mode: row.mode,
     created_at: row.created_at.iso8601, verified_at: row.verified_at&.iso8601, order_id: order.id, order_reference: order.reference,
     title: order.title, category: order.category, amount: order.total, currency: order.currency,
     customer: order.payer.full_name, email: order.payer.email,
     receipt: order.documents.find { |document| document.kind == 'receipt' }&.id}
  end

  def csv_cell(value)
    value.is_a?(String) && value.match?(/\A[=+@\-\t\r\n]/) ? "'#{value}" : value
  end
end
