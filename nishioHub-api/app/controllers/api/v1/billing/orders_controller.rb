class Api::V1::Billing::OrdersController < ApplicationController
  before_action :authenticate_user!
  before_action {response.headers['Cache-Control']='private, no-store'}
  rescue_from Payments::Gateway::Unavailable do |error|
    render json:{detail:error.message},status: :service_unavailable
  end
  def index
    scope=Payments::Policy.scope(current_user).order(id: :desc)
    render json:{orders:scope.limit(100).map{|order|serialize(order)},total:scope.count,
      subscriptions:Billing::Subscription.where('payer_id = :id OR beneficiary_id = :id',id:current_user.id).includes(:plan).order(id: :desc).limit(50).map{|row|{id:row.id,name:row.plan.name,features:row.features,starts_at:row.starts_at,ends_at:row.ends_at,cancelled_at:row.cancelled_at,order_id:row.order_id}},
      requests:Billing::Request.where(requester:current_user).order(id: :desc).limit(50).as_json(only:%i[id kind order_id amount currency reason status created_at]),
      adult_payer:Payments::Policy.adult?(current_user),gateway:Payments::Pesapal::Configuration.status}
  end
  def show
    order=Payments::Policy.scope(current_user).find(params[:id])
    render json:serialize(order)
  end
  def create
    order=Payments::CreateOrder.call(actor:current_user,kind:params.require(:kind).to_s,id:params.require(:source_id),key:params.require(:idempotency_key),beneficiary_id:params[:beneficiary_id])
    render json:serialize(order),status: :created
  end
  def checkout
    order=Payments::Policy.scope(current_user).find(params[:id])
    raise Administration::Rejected.new('Accept the purchase terms before continuing',:unprocessable_entity) unless params[:terms_accepted]==true
    attempt=Payments::InitiatePayment.call(order,current_user)
    render json:{checkout_url:attempt.checkout_url,order:serialize(order.reload)}
  end
  def verify
    order=Payments::Policy.scope(current_user).find(params[:id])
    raise Administration::Rejected,'Only the payer can verify checkout' unless order.payer_id==current_user.id
    raise Administration::Rejected.new('Please wait before refreshing payment status',:too_many_requests) unless EmailRequestLimit.allow?("payment-verify-#{current_user.id}-#{order.id}",limit:30)
    attempt=order.payment_attempts.where.not(tracking_id:nil).order(id: :desc).first
    Payments::VerifyPayment.call(attempt) if attempt
    render json:serialize(order.reload)
  end
  def document
    order=Payments::Policy.scope(current_user).find(params[:id]);document=order.documents.find(params[:document_id])
    send_data Payments::DocumentPdf.render(document),type:'application/pdf',filename:"#{document.reference}.pdf",disposition:'attachment'
  end
  def cancel_subscription
    subscription=Billing::Subscription.where(payer:current_user).find(params[:id])
    subscription.update!(cancelled_at:Time.current)
    Payments::Policy.audit(current_user,'subscription.cancelled',subscription)
    render json:{detail:'Membership cancelled. No automatic payments are scheduled.'}
  end
  def request_review
    order=Payments::Policy.scope(current_user).find(params[:id])
    raise Administration::Rejected,'Only the payer may request financial adjustments' unless order.payer_id==current_user.id
    order.with_lock do
      raise Administration::Rejected.new('Only paid orders can be reviewed',:unprocessable_entity) unless order.status=='paid'
      raise Administration::Rejected.new('An unresolved request already exists',:conflict) if Billing::Request.where(order:order,status:%w[requested approved submitted uncertain]).exists?
      kind=params[:kind].to_s
      raise Administration::Rejected.new('Choose refund or dispute',:unprocessable_entity) unless kind.in?(%w[refund dispute])
      row=Billing::Request.create!(requester:current_user,order:order,kind:kind,amount:order.total,currency:order.currency,reason:params.require(:reason))
      Billing::Earning.where(order:order,status:%w[pending available]).update_all(status:'disputed')
      Payments::Policy.audit(current_user,'request.created',row)
      Payments::Notifications.send('refund_requested',order,key:row.id)
      render json:row.as_json(only:%i[id kind status]),status: :created
    end
  end
  private
  def serialize(order)
    order.as_json(only:%i[id reference title category currency subtotal discount funding tax total commission_bps commission_amount status paid_at created_at expires_at beneficiary_id payer_id]).merge(
      source_type:order.source_type,source_id:order.source_id,payer_name:order.payer.full_name,beneficiary_name:order.beneficiary.full_name,
      policy:order.snapshot['policy'],documents:order.documents.map{|document|{id:document.id,kind:document.kind,reference:document.reference}},
      payment:order.payment_attempts.order(id: :desc).first&.as_json(only:%i[id reference status provider_status payment_method verified_at mode]))
  end
end
