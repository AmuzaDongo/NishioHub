class Api::V1::Billing::PesapalController < ApplicationController
  before_action {response.headers['Cache-Control']='no-store'}
  def ipn
    attempt=find_attempt!
    Payments::VerifyPayment.call(attempt,tracking_id:params[:OrderTrackingId])
    render json:{orderNotificationType:'IPNCHANGE',orderTrackingId:attempt.tracking_id,orderMerchantReference:attempt.reference,status:200}
  rescue Payments::Gateway::Unavailable
    render json:{status:500},status: :service_unavailable
  end
  def callback
    attempt=find_attempt!
    Payments::VerifyPayment.call(attempt,tracking_id:params[:OrderTrackingId])
    redirect_to "#{MailIdentity.frontend}/payments/processing?order_id=#{attempt.order_id}",allow_other_host:true
  end
  private
  def find_attempt!
    tracking=params[:OrderTrackingId].to_s;reference=params[:OrderMerchantReference].to_s
    raise ActiveRecord::RecordNotFound unless tracking.match?(/\A[0-9a-f-]{36}\z/i) && reference.match?(/\APAY-[0-9a-f]{24}\z/)
    attempt=Billing::PaymentAttempt.find_by!(reference:reference)
    raise ActiveRecord::RecordNotFound if attempt.tracking_id.present?&&attempt.tracking_id!=tracking
    attempt
  end
end
