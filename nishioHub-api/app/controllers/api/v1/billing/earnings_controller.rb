class Api::V1::Billing::EarningsController < ApplicationController
  before_action :authenticate_user!
  before_action :require_mentor!
  before_action {response.headers['Cache-Control']='private, no-store'}
  def index
    scope=Billing::Earning.where(mentor:current_user)
    render json:{earnings:scope.includes(:order).order(id: :desc).limit(100).map{|row|row.as_json(only:%i[id order_id gross commission amount currency status settled_at available_at created_at]).merge(title:row.order.title)},
      balances:scope.group(:currency,:status).sum(:amount).map{|(currency,status),amount|{currency:currency,status:status,amount:amount}},
      requests:Billing::Request.where(requester:current_user,kind:'payout').order(id: :desc).limit(100).as_json(only:%i[id amount currency status evidence_reference created_at]),
      methods:Billing::PayoutMethod.where(user:current_user).as_json(only:%i[id label verified_at]),minimum:Payments::Policy.config['payout_minimum'],verified:current_user.mentor_profile&.is_verified}
  end
  def payout_method
    Payments::Policy.payer!(current_user,current_user)
    details=params.require(:details).to_s.strip
    raise Administration::Rejected.new('Provide an approved transfer destination, at most 500 characters',:unprocessable_entity) unless details.length.between?(5,500)
    row=Billing::PayoutMethod.new(user:current_user,label:params.require(:label));row.details=details;row.save!
    Payments::Policy.audit(current_user,'payout_method.submitted',row)
    render json:{id:row.id,label:row.label,verified_at:nil},status: :created
  end
  def request_payout
    Payments::Policy.payer!(current_user,current_user)
    raise Administration::Rejected,'Verified mentor identity required' unless current_user.mentor_profile&.is_verified
    current_user.with_lock do
      method=Billing::PayoutMethod.where(user:current_user).where.not(verified_at:nil).find(params[:method_id])
      blocked=Billing::Request.where(kind:%w[refund dispute],status:%w[requested approved submitted uncertain]).where.not(order_id:nil).select(:order_id)
      earnings=Billing::Earning.where(mentor:current_user,status:'available',currency:params[:currency]).where.not(order_id:blocked).lock.to_a
      raise Administration::Rejected.new('No available earnings',:unprocessable_entity) if earnings.empty?
      amount=earnings.sum(&:amount)
      minimum=Payments::Policy.config.fetch('payout_minimum')
      raise Administration::Rejected.new('Minimum payout has not been reached; non-UGX payouts need an approved currency-specific arrangement.',:unprocessable_entity) unless params[:currency]=='UGX'&&amount>=minimum
      row=Billing::Request.create!(kind:'payout',requester:current_user,amount:amount,currency:params[:currency],reason:'Mentor payout request',details:{earning_ids:earnings.map(&:id),method_id:method.id})
      earnings.each{|earning|earning.update!(status:'reserved')}
      Payments::Policy.audit(current_user,'payout.requested',row)
      render json:{id:row.id,status:row.status},status: :created
    end
  end
end
