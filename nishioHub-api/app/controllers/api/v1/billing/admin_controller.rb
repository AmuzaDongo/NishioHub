require 'csv'
class Api::V1::Billing::AdminController < ApplicationController
  before_action :authenticate_user!
  before_action {Payments::Policy.authorize!(current_user)}
  before_action {response.headers['Cache-Control']='private, no-store'}
  rescue_from Payments::Gateway::Unavailable do |error|
    render json:{detail:error.message},status: :service_unavailable
  end
  def index
    scope=Billing::Order.all
    scope=scope.where(status:params[:status]) if params[:status].present?
    scope=scope.where(currency:params[:currency]) if params[:currency].present?
    scope=scope.where(category:params[:category]) if params[:category].present?
    if params[:q].present?
      q="%#{Billing::Order.sanitize_sql_like(params[:q].to_s.first(150))}%"
      scope=scope.where('reference ILIKE :q OR title ILIKE :q',q:q)
    end
    if params[:from].present? || params[:to].present?
      scope=scope.where(created_at:Date.iso8601(params[:from]).beginning_of_day..) if params[:from].present?
      scope=scope.where(created_at:..Date.iso8601(params[:to]).end_of_day) if params[:to].present?
    end
    page=[params[:page].to_i,1].max
    render json:{orders:scope.includes(:payer,:beneficiary).order(id: :desc).offset((page-1)*20).limit(20).map{|order|order.as_json(only:%i[id reference title category currency total status created_at payer_id beneficiary_id]).merge(payer:order.payer.full_name,beneficiary:order.beneficiary.full_name)},total:scope.count,page:page,
      balances:Billing::LedgerEntry.joins(:ledger_transaction).group('billing_ledger_transactions.currency',:account).sum(:amount).map{|(currency,account),amount|{currency:currency,account:account,amount:amount}},
      requests:Billing::Request.order(id: :desc).limit(100).as_json(only:%i[id kind amount currency reason status order_id requester_id approver_id evidence_reference created_at]),
      gateway:Payments::Pesapal::Configuration.status,settings:Payments::Policy.config,
      capabilities:{configure:current_user.management_permission?('finance.configure'),approve:current_user.management_permission?('finance.approve'),gateway:current_user.management_permission?('finance.gateway')},
      audits:Billing::AuditLog.order(id: :desc).limit(50).as_json(only:%i[id actor_id action target_type target_id details created_at])}
  rescue Date::Error
    raise Administration::Rejected.new('Choose valid dates',:unprocessable_entity)
  end
  def show
    order=Billing::Order.find(params[:id])
    render json:{order:order.as_json(except:[:idempotency_key]),attempts:order.payment_attempts.as_json(except:[:checkout_url,:confirmation_code]),documents:order.documents.as_json,
      ledger:order.ledger_transactions.includes(:ledger_entries).map{|row|row.as_json.merge(entries:row.ledger_entries.as_json)},audits:Billing::AuditLog.where(target:order).order(id: :desc).as_json}
  end
  def verify
    Payments::Policy.authorize!(current_user,'finance.approve')
    attempt=Billing::PaymentAttempt.find(params[:id]);Payments::VerifyPayment.call(attempt,tracking_id:params[:tracking_id].presence)
    Payments::Policy.audit(current_user,'payment.manually_verified',attempt)
    render json:{status:attempt.reload.status}
  end
  def settings
    Payments::Policy.authorize!(current_user,'finance.configure')
    config=params.require(:settings).permit(:commission_bps,:payout_minimum,:dispute_days,:grace_days,:pricing_minimum,:pricing_maximum).to_h.transform_values{|value|Integer(value.to_s,10)}
    bounds={'commission_bps'=>0..10000,'payout_minimum'=>1..1000000000000,'dispute_days'=>0..365,'grace_days'=>0..90,'pricing_minimum'=>0..1000000000000,'pricing_maximum'=>1..1000000000000}
    raise ArgumentError unless config.all?{|key,value|bounds.fetch(key).include?(value)}
    SystemSetting.current.with_lock do
      row=SystemSetting.current;row.update!(finance_config:row.finance_config.merge(config))
      Payments::Policy.audit(current_user,'settings.updated',row,config)
    end
    render json:Payments::Policy.config
  rescue ArgumentError,TypeError
    raise Administration::Rejected.new('Choose valid financial settings',:unprocessable_entity)
  end
  def plans
    render json:{plans:Billing::Plan.includes(:prices).order(:id).map{|plan|plan.as_json.merge(prices:plan.prices.as_json)},commissions:Billing::CommissionRule.order(id: :desc).limit(100).as_json,offerings:Billing::Offering.order(id: :desc).limit(100).as_json}
  end
  def save_plan
    Payments::Policy.authorize!(current_user,'finance.configure')
    plan=params[:id].present? ? Billing::Plan.find(params[:id]) : Billing::Plan.new
    data=params.require(:plan).permit(:name,:audience,:seat_limit,:published,features:[],presentation:[:subtitle,:badge,:tone,:position,{feature_labels:{}}])
    if data.key?('published')
      data['archived_at']=data['published'].in?([true,'true']) ? nil : (plan.persisted? ? Time.current : nil)
    end
    Billing::Plan.transaction{plan.update!(data);Payments::Policy.audit(current_user,'plan.saved',plan)}
    render json:plan,status: :ok
  end
  def add_price
    Payments::Policy.authorize!(current_user,'finance.configure')
    plan=Billing::Plan.find(params[:id])
    Billing::Price.transaction do
      price=plan.prices.create!(params.require(:price).permit(:amount,:currency,:months,:eligibility,:effective_at))
      plan.touch
      Payments::Policy.audit(current_user,'price.created',price)
      render json:price,status: :created
    end
  end
  def archive_price
    Payments::Policy.authorize!(current_user,'finance.configure')
    row=Billing::Price.find(params[:id]);row.update!(active:false);row.plan.touch;Payments::Policy.audit(current_user,'price.archived',row)
    head :no_content
  end
  def commission
    Payments::Policy.authorize!(current_user,'finance.configure')
    row=Billing::CommissionRule.create!(params.require(:rule).permit(:scope_type,:scope_id,:basis_points,:effective_at,:ends_at).merge(created_by:current_user))
    Payments::Policy.audit(current_user,'commission.created',row)
    render json:row,status: :created
  end
  def offering
    Payments::Policy.authorize!(current_user,'finance.configure')
    data=params.require(:offering).permit(:source_type,:source_id,:title,:amount,:currency,:published,:policy)
    raise Administration::Rejected.new('Choose a supported product',:unprocessable_entity) unless %w[PlatformProgram PlatformResource Event].include?(data[:source_type])
    row=Billing::Offering.find_or_initialize_by(source_type:data[:source_type],source_id:data[:source_id]);row.update!(data)
    Payments::Policy.audit(current_user,'offering.saved',row)
    render json:row
  end
  def authorize_payer
    Payments::Policy.authorize!(current_user,'finance.approve')
    data=params.require(:authorization).permit(:payer_id,:beneficiary_id,:relationship,:expires_at,:evidence_reference)
    payer=User.find(data[:payer_id]);raise Administration::Rejected,'Payer must be an adult' unless Payments::Policy.adult?(payer)
    row=Billing::Authorization.create!(data.merge(verified_by:current_user))
    Payments::Policy.audit(current_user,'payer.relationship_verified',row,{relationship:row.relationship})
    render json:{id:row.id},status: :created
  end
  def gateway
    Payments::Policy.authorize!(current_user,'finance.gateway')
    client=Payments::Gateway.client
    if params[:operation]=='register_ipn'
      result=client.register_ipn
      Payments::Policy.audit(current_user,'gateway.ipn_registered',current_user,{ipn_id:result['ipn_id']})
      render json:{ipn_id:result['ipn_id'],url:result['url'],method:result['ipn_notification_type_description']}
    else
      rows=client.ipns
      render json:{endpoints:Array(rows).map{|row|row.slice('ipn_id','url','ipn_status','ipn_notification_type_description')}}
    end
  end
  def approve_request
    Payments::Policy.authorize!(current_user,'finance.approve')
    row=Billing::Request.find(params[:id])
    row.with_lock do
      raise Administration::Rejected,'You cannot approve your own request' if row.requester_id==current_user.id
      raise Administration::Rejected.new('Request is not awaiting approval',:conflict) unless row.status=='requested'
      row.update!(status:params[:reject]==true ? 'rejected' : 'approved',approver:current_user,approved_at:Time.current)
      if row.status=='rejected'
        if row.kind=='payout'
          Billing::Earning.where(id:row.details['earning_ids'],mentor_id:row.requester_id,status:'reserved').update_all(status:'available')
        elsif row.order_id
          Billing::Earning.where(order_id:row.order_id,status:'disputed').update_all(status:'pending')
        end
      end
      Payments::Policy.audit(current_user,'request.reviewed',row,{status:row.status})
    end
    render json:row
  end
  def submit_refund
    Payments::Policy.authorize!(current_user,'finance.approve')
    row=Billing::Request.find(params[:id])
    row.with_lock do
      raise Administration::Rejected.new('An approved full refund is required',:unprocessable_entity) unless row.kind=='refund'&&row.status=='approved'&&row.order.status=='paid'&&row.amount==row.order.total
      raise Administration::Rejected,'Requester cannot submit their own refund' if row.requester_id==current_user.id
      row.update!(status:'submitted')
    end
    begin
      attempt=row.order.payment_attempts.find_by!(status:'completed')
      Payments::Gateway.client(attempt.mode).refund(attempt,row.amount,current_user,row.reason)
      Payments::Policy.audit(current_user,'refund.submitted',row)
    rescue StandardError
      row.update!(status:'uncertain');raise Payments::Gateway::Uncertain,'Refund submission needs provider reconciliation; do not submit again.'
    end
    render json:{status:'submitted',detail:'Provider acceptance is not completion. Reconcile the final outcome.'}
  end
  def settlement
    Payments::Policy.authorize!(current_user,'finance.approve')
    order=Billing::Order.find(params[:id]);evidence=params.require(:evidence_reference).to_s.strip
    raise Administration::Rejected.new('Provide a settlement evidence reference',:unprocessable_entity) unless evidence.length.between?(5,200)
    raise Administration::Rejected.new('Settlement currency must match the order',:unprocessable_entity) if params[:currency].present? && params[:currency] != order.currency
    fee=Integer(params.fetch(:fee,0).to_s,10)
    order.with_lock do
      raise Administration::Rejected.new('Only paid, un-settled orders can be reconciled',:conflict) unless order.status=='paid'&&!Billing::LedgerTransaction.exists?(reference:"settlement-#{order.id}")
      raise Administration::Rejected.new('Choose a valid processing fee',:unprocessable_entity) unless fee.between?(0,order.total)
      entries=[{account:'gateway_receivable',amount:-order.total},{account:'cash',amount:order.total-fee}]
      entries<<{account:'processing_expense',amount:fee} if fee.positive?
      Payments::Ledger.post!(reference:"settlement-#{order.id}",currency:order.currency,kind:'settlement',order:order,entries:entries)
      Billing::Earning.where(order:order).update_all(settled_at:Time.current)
      Payments::Policy.audit(current_user,'settlement.recorded',order,{evidence_reference:evidence,fee:fee})
    end
    head :no_content
  end
  def payout_methods
    Payments::Policy.authorize!(current_user,'finance.approve')
    render json:{methods:Billing::PayoutMethod.order(id: :desc).limit(100).map{|row|{id:row.id,user_id:row.user_id,label:row.label,verified_at:row.verified_at}}}
  end
  def verify_payout_method
    Payments::Policy.authorize!(current_user,'finance.approve')
    row=Billing::PayoutMethod.find(params[:id])
    raise Administration::Rejected,'You cannot verify your own payout arrangement' if row.user_id==current_user.id
    if params[:reveal]==true
      Payments::Policy.audit(current_user,'payout_method.reviewed',row)
      return render json:{details:row.details}
    end
    raise Administration::Rejected.new('Evidence of destination verification is required',:unprocessable_entity) if params[:evidence_reference].to_s.strip.length<5
    row.update!(verified_by:current_user,verified_at:Time.current)
    Payments::Policy.audit(current_user,'payout_method.verified',row,{evidence_reference:params[:evidence_reference].to_s.first(200)})
    head :no_content
  end
  def complete_payout
    Payments::Policy.authorize!(current_user,'finance.approve')
    row=Billing::Request.find(params[:id]);evidence=params.require(:evidence_reference).to_s.strip
    row.with_lock do
      raise Administration::Rejected,'A separate operator must record completion' if current_user.id.in?([row.requester_id,row.approver_id])
      raise Administration::Rejected.new('An approved payout and transfer evidence are required',:unprocessable_entity) unless row.kind=='payout'&&row.status=='approved'&&evidence.length.between?(5,200)
      earnings=Billing::Earning.where(id:row.details['earning_ids'],mentor_id:row.requester_id,status:'reserved').lock.to_a
      raise Administration::Rejected.new('Earnings are no longer eligible',:conflict) unless earnings.sum(&:amount)==row.amount && row.requester.mentor_profile&.is_verified
      raise Administration::Rejected.new('A refund or dispute must be resolved first',:conflict) if Billing::Request.where(order_id:earnings.map(&:order_id),kind:%w[refund dispute],status:%w[requested approved submitted uncertain]).exists?
      raise Administration::Rejected,'Payout arrangement must remain verified' unless Billing::PayoutMethod.where(id:row.details['method_id'],user_id:row.requester_id).where.not(verified_at:nil).exists?
      Payments::Ledger.post!(reference:"payout-#{row.id}",currency:row.currency,kind:'payout',entries:[{account:'mentor_payable',owner_id:row.requester_id,amount:row.amount},{account:'cash',amount:-row.amount}])
      earnings.each{|earning|earning.update!(status:'paid')}
      row.update!(status:'completed',completed_at:Time.current,evidence_reference:evidence)
      Payments::Policy.audit(current_user,'payout.completed',row,{evidence_reference:evidence})
    end
    head :no_content
  end
  def document
    order=Billing::Order.find(params[:id]);document=order.documents.find(params[:document_id])
    Payments::Policy.audit(current_user,'document.downloaded',document)
    send_data Payments::DocumentPdf.render(document),type:'application/pdf',filename:"#{document.reference}.pdf"
  end
  def export
    scope=Billing::Order.order(id: :desc).limit(10000)
    text=CSV.generate{|csv|csv<<%w[Reference Category Currency AmountMinorUnits Status Created];scope.each{|row|csv<<[row.reference,row.category,row.currency,row.total,row.status,row.created_at.iso8601]}}
    Payments::Policy.audit(current_user,'finance.exported',current_user,{count:scope.count})
    send_data text,type:'text/csv',filename:'nishiohub-finance.csv'
  end
end
