class Api::V1::CommunicationsController < ApplicationController
  before_action :require_admin!
  before_action do
    render_error('Super Admin access required',:forbidden) unless current_user.super_admin?
  end
  before_action { response.headers['Cache-Control']='private, no-store' }
  def index
    scope=EmailDelivery.all
    if params[:q].present?
      query="%#{EmailDelivery.sanitize_sql_like(params[:q].to_s.first(150))}%"
      scope=scope.where('recipient_email ILIKE :q OR subject ILIKE :q',q:query)
    end
    scope=scope.where(status:params[:status]) if EmailDelivery::STATUSES.include?(params[:status])
    scope=scope.where(category:params[:category]) if (MailIdentity::NAMES.keys+['general']).include?(params[:category])
    %w[from to].each do |key|
      next if params[key].blank?
      date=Date.iso8601(params[key].to_s)
      scope=key=='from' ? scope.where(created_at:date.beginning_of_day..) : scope.where(created_at:..date.end_of_day)
    end
    page=params.fetch(:page,'1').to_i.clamp(1,100_000)
    counts=scope.group(:status).count
    trends=scope.where(created_at:30.days.ago..).group("DATE(created_at)",:status).count.map{|(date,status),count|{date:date,status:status,count:count}}
    attempted=scope.where('attempts > 0').count
    accepted=scope.where.not(sent_at:nil).count
    delivered=scope.where.not(delivered_at:nil).count
    failed=scope.where(status:%w[failed bounced]).count
    statistics={accepted:accepted,delivered:delivered,failure_rate:attempted.positive? ? (100.0*failed/attempted).round(1) : nil,confirmed_delivery_rate:accepted.positive? ? (100.0*delivered/accepted).round(1) : nil}
    render json:{statistics:statistics,items:scope.order(created_at: :desc,id: :desc).offset((page-1)*20).limit(20).as_json(only:log_fields),total:scope.count,page:page,counts:counts,categories:scope.group(:category).count,trends:trends,configuration:configuration}
  rescue Date::Error
    render_error('Use dates in YYYY-MM-DD format',:unprocessable_entity)
  end
  def templates
    render json:EmailCatalog::EVENTS.map{|event,(category,subject,_,_)|{event:event,category:category,subject:subject,sender:MailIdentity.from(category)}}
  end
  def preview
    event=params[:event]
    return render_error('Unknown template',:not_found) unless EmailCatalog::EVENTS.key?(event)
    message=CommunicationMailer.with(preview:event).preview.message
    render json:{html:message.html_part.body.decoded,text:message.text_part.body.decoded}
  end
  def test_email
    return render_error('Mailtrap is not configured',:unprocessable_entity) unless MailIdentity.configured?
    return render_error('Test email limit reached',:too_many_requests) unless EmailRequestLimit.allow?("email-test:#{current_user.id}",limit:3)
    delivery=EmailDelivery.record!(event:'test',recipient:current_user.email,user:current_user,key:"test-#{current_user.id}-#{SecureRandom.uuid}")
    Administration.audit!(current_user,'email.test',delivery,{event:'test'})
    render json:{detail:'Test email queued to your own account address.',id:delivery.id},status: :accepted
  end
  def retry_delivery
    delivery=EmailDelivery.find(params[:id])
    delivery.with_lock do
      return render_error('This delivery cannot be retried safely',:conflict) unless %w[failed deferred].include?(delivery.status) && delivery.attempts<5 && delivery.sent_at.nil?
      return render_error('Delivery is no longer eligible',:conflict) unless delivery.permitted?
      delivery.update!(status:'pending',error_message:nil,failed_at:nil)
      Administration.audit!(current_user,'email.retry',delivery,{event:delivery.event})
    end
    delivery.enqueue
    render json:{detail:'Delivery queued for retry.'},status: :accepted
  end
  private
  def log_fields
    %i[id recipient_email sender_email sender_name subject category event status attempts provider provider_message_id error_message queued_at sent_at delivered_at failed_at created_at]
  end
  def configuration
    worker=EmailWorkerStatus.snapshot
    {provider:'Mailtrap',domain:'nishiohub.com',from:MailIdentity::INFO,support:MailIdentity::SUPPORT,reply_to:MailIdentity::SUPPORT,configured:MailIdentity.configured?,paused:MailIdentity.paused?,sandbox:Rails.env.development?||ENV['APP_ENV']=='staging',worker_active:worker[:worker_active],worker_status:worker[:worker_status],webhook_configured:MailtrapConnection.webhook_secret.present?,last_accepted:EmailDelivery.maximum(:sent_at),last_delivered:EmailDelivery.maximum(:delivered_at),marketing_enabled:false,retention_days:90}
  end
end
