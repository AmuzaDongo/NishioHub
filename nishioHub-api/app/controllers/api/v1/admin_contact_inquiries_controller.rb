require 'csv'
class Api::V1::AdminContactInquiriesController < ApplicationController
  before_action :require_admin!
  before_action ->{Administration.authorize!(current_user,'system.manage')}
  before_action {response.headers['Cache-Control']='private, no-store'}

  def index
    scope=filtered_scope;total=scope.count;page=number(:page,1,1..100000);size=number(:per_page,10,[10,20,25,50])
    counts=scope.group(:workflow_status).count
    render json:{items:ordered(scope).includes(assignee:[:role,:additional_roles]).offset((page-1)*size).limit(size).map{|item|serialize(item)},
      meta:{page:page,per_page:size,total:total,total_pages:(total/size.to_f).ceil},
      stats:{total:total,open:counts.fetch('open',0),in_progress:counts.fetch('in_progress',0),resolved:counts.fetch('resolved',0),escalated:counts.fetch('escalated',0),resolution_rate:total.positive? ? (100.0*counts.fetch('resolved',0)/total).round(1) : 0},
      assignees:staff.map{|user|person(user)},categories:PublicInquiry::CATEGORIES,capabilities:{restricted:current_user.super_admin?,reply:true}}
  end
  def show
    inquiry=visible.find(params[:id]);audit_view(inquiry)
    render json:detail(inquiry)
  end
  def update
    inquiry=nil
    write do
      inquiry=visible.lock.find(params[:id]);revision!(inquiry)
      source=params.require(:inquiry)
      raise Administration::Rejected.new('Inquiry must be an object',:unprocessable_entity) unless source.is_a?(ActionController::Parameters)
      data=source.permit(:workflow_status,:priority,:assignee_id,:category).to_h
      raise Administration::Rejected.new('Review event hosting categories through the request workflow.',:unprocessable_entity) if data['category'] && (inquiry.category=='event_hosting'||data['category']=='event_hosting') && data['category']!=inquiry.category
      raise Administration::Rejected.new('Use Escalate to Safeguarding to restrict this inquiry.',:unprocessable_entity) if data['category']=='safeguarding' && inquiry.category!='safeguarding'
      old=inquiry.attributes.slice(*data.keys)
      inquiry.assign_attributes(data)
      validate_assignee!(inquiry)
      inquiry.save!
      Administration.audit!(current_user,'contact.updated',inquiry,{before:old,after:inquiry.attributes.slice(*data.keys)})
    end
    render json:detail(inquiry)
  end
  def create
    inquiry=nil
    write do
      raise Administration::Rejected.new('Too many new inquiries. Try again later.',:too_many_requests) unless EmailRequestLimit.allow?("staff-inquiry:#{current_user.id}",limit:20)
      source=params.require(:inquiry)
      raise Administration::Rejected.new('Inquiry must be an object',:unprocessable_entity) unless source.is_a?(ActionController::Parameters)
      data=source.permit(:name,:email,:phone_number,:subject,:message,:category,:priority,:submission_key).to_h
      raise Administration::Rejected.new('Use an authenticated host request for event hosting.',:unprocessable_entity) if data['category']=='event_hosting'
      raise Administration::Rejected.new('A submission identifier is required',:unprocessable_entity) if data['submission_key'].blank?
      inquiry=PublicInquiry.find_by(submission_key:data['submission_key'])
      if inquiry
        normalized=PublicInquiry.new(data);normalized.valid?
        same=%w[name email phone_number subject message category priority].all?{|key|inquiry.public_send(key)==normalized.public_send(key)}
        raise Administration::Rejected.new('This submission identifier was already used.',:conflict) unless same
      else
        inquiry=PublicInquiry.new(data.merge('ip_digest'=>OpenSSL::HMAC.hexdigest('SHA256',Rails.application.secret_key_base,"staff-contact:#{current_user.id}")))
        inquiry.save!
        Administration.audit!(current_user,'contact.created',inquiry,{category:inquiry.category})
      end
    end
    if inquiry.restricted_contact? && !current_user.super_admin?
      render json:{inquiry:nil,restricted:true},status: :created
    else
      render json:detail(inquiry),status: :created
    end
  end
  def add_entry
    inquiry=nil;entry=nil
    write do
      inquiry=visible.lock.find(params[:id]);source=params.require(:entry)
      raise Administration::Rejected.new('Entry must be an object',:unprocessable_entity) unless source.is_a?(ActionController::Parameters)
      data=source.permit(:kind,:body,:client_nonce).to_h;body=data['body'].to_s.strip
      entry=inquiry.inquiry_entries.find_by(client_nonce:data['client_nonce']) if data['client_nonce'].present?
      if entry
        raise Administration::Rejected.new('This entry identifier was already used.',:conflict) unless entry.author_id==current_user.id && entry.kind==data['kind'] && entry.body==body
      else
        revision!(inquiry)
        raise Administration::Rejected.new('Safeguarding replies require the restricted handling process; ordinary email replies are disabled.',:unprocessable_entity) if inquiry.restricted_contact? && data['kind']=='reply'
        entry=inquiry.inquiry_entries.create!(data.merge('body'=>body,'author'=>current_user))
        if entry.kind=='reply'
          raise Administration::Rejected.new('Too many replies. Try again later.',:too_many_requests) unless EmailRequestLimit.allow?("staff-reply:#{current_user.id}",limit:60)
          route=%w[support account billing feedback].include?(inquiry.category) ? 'support' : {'partnership'=>'partnerships','school'=>'schools','mentorship'=>'mentorship','events'=>'events','event_hosting'=>'events','programs'=>'programs'}.fetch(inquiry.category,'general')
          EmailDelivery.record!(event:'inquiry_reply',recipient:inquiry.email,source:entry,category:route,key:"inquiry-reply-#{entry.id}")
          inquiry.update!(workflow_status:'in_progress') if inquiry.workflow_status=='open'
        end
        inquiry.touch
        Administration.audit!(current_user,"contact.#{entry.kind}_added",inquiry,{entry_id:entry.id})
      end
    end
    render json:detail(inquiry),status: :created
  end
  def safeguarding
    inquiry=nil
    write do
      inquiry=visible.lock.find(params[:id]);revision!(inquiry)
      inquiry.assign_attributes(safeguarding_flag:true,workflow_status:'escalated',priority:'high')
      inquiry.assignee=nil unless inquiry.assignee&.super_admin?
      inquiry.save!
      Administration.audit!(current_user,'contact.safeguarding_escalated',inquiry,{})
      Notification.deliver(user:current_user,source_key:"contact-escalated-#{inquiry.id}",title:'Inquiry Escalated',message:'This inquiry now requires restricted staff review.',category:'system',topic:'platform',icon:'bell',href:'/admin/inquiries')
    end
    current_user.super_admin? ? (render json:detail(inquiry)) : (render json:{inquiry:nil,restricted:true})
  end
  def export
    scope=filtered_scope.where(safeguarding_flag:false).where.not(category:'safeguarding')
    if params[:ids].present?
      ids=params[:ids].to_s.split(',')
      raise Administration::Rejected.new('Choose valid inquiry IDs',:unprocessable_entity) unless ids.size<=500 && ids.all?{|id|id.match?(/\A[1-9]\d*\z/)}
      scope=scope.where(id:ids)
    end
    raise Administration::Rejected.new('Narrow the export to at most 10,000 inquiries.',:unprocessable_entity) if scope.count>10000
    count=scope.count
    data=CSV.generate do |csv|
      csv<<%w[Ticket Reference Name Email Phone Category Subject Status Priority Assignee Created Message]
      ordered(scope).includes(:assignee).each do |item|
        csv<<[item.ticket_id,item.reference,item.name,item.email,item.phone_number,item.category,item.subject,item.workflow_status,item.priority,item.assignee&.full_name,item.created_at.iso8601,item.message].map{|value|safe_csv(value)}
      end
    end
    Administration.audit!(current_user,'contact.exported',current_user,{count:count})
    send_data data,type:'text/csv; charset=utf-8',filename:"nishiohub-contact-inquiries-#{Date.current.iso8601}.csv"
  end
  def upload
    inquiry=nil
    write do
      inquiry=visible.lock.find(params[:id]);revision!(inquiry)
      file=params.require(:file)
      raise Administration::Rejected.new('Choose a PDF, image or text file.',:unprocessable_entity) unless file.is_a?(ActionDispatch::Http::UploadedFile) && %w[application/pdf image/jpeg image/png image/webp text/plain].include?(file.content_type)
      raise Administration::Rejected.new('Limit each inquiry to 20 files.',:unprocessable_entity) if inquiry.contact_files.count>=20
      inquiry.contact_files.attach(ChatMessage.upload!(file));inquiry.touch
      Administration.audit!(current_user,'contact.file_added',inquiry,{})
    end
    render json:detail(inquiry),status: :created
  end
  def download
    inquiry=visible.find(params[:id]);file=inquiry.contact_files.find(params[:file_id]);audit_view(inquiry)
    send_data file.download,type:file.content_type,filename:file.filename.to_s,disposition:'attachment'
  end
  def remove_file
    inquiry=nil
    write do
      inquiry=visible.lock.find(params[:id]);revision!(inquiry)
      file=inquiry.contact_files.find(params[:file_id]);file.purge_later;inquiry.touch
      Administration.audit!(current_user,'contact.file_removed',inquiry,{file_id:file.id})
    end
    render json:detail(inquiry)
  end
  private
  def visible = PublicInquiry.for_staff(current_user)
  def staff
    User.with_role('admin').or(User.with_role('super_admin')).where(is_active:true).includes(:role,:additional_roles).select{|user|user.platform_admin? && user.management_permission?('system.manage')}
  end
  def person(user) = {id:user.id,name:user.full_name,avatar:user.avatar_url,super_admin:user.super_admin?}
  def serialize(item)
    EventHostingWorkflow.serialize(item).merge('ticket_id'=>item.ticket_id,'workflow_status'=>item.workflow_status,'priority'=>item.priority,'assignee_id'=>item.assignee_id,'assignee'=>item.assignee && person(item.assignee),'restricted'=>item.restricted_contact?,'resolved_at'=>item.resolved_at,'safeguarding_reviewed'=>item.safeguarding_reviewed)
  end
  def detail(item)
    entries=item.inquiry_entries.includes(:author).order(created_at: :desc,id: :desc).limit(100)
    entry_ids=entries.map(&:id);deliveries=EmailDelivery.where(source_type:'InquiryEntry',source_id:entry_ids).index_by(&:source_id)
    audits=AdministrationAudit.where(target_type:'PublicInquiry',target_id:item.id)
    {inquiry:serialize(item),entries:entries.map{|entry|{id:entry.id,kind:entry.kind,body:entry.body,author:entry.author&.full_name,created_at:entry.created_at,email_status:deliveries[entry.id]&.status}},
      files:item.contact_files.map{|file|{id:file.id,name:file.filename.to_s,size:file.byte_size,content_type:file.content_type}},
      activity:audits.order(id: :desc).limit(30).as_json(only:%i[id action actor_name changeset created_at]),activity_total:audits.count,
      related:{program:item.program_details.presence,event:item.event_details.presence,partnership:item.partnership_details.presence}}
  end
  def write
    Administration.transaction do
      current_user.reload
      raise Administration::Rejected,'Account is inactive' unless current_user.is_active?
      Administration.authorize!(current_user,'system.manage')
      yield
    end
  end
  def revision!(item)
    value=params[:lock_version]
    raise Administration::Rejected.new('This inquiry changed. Reload it before saving.',:conflict) unless value.to_s.match?(/\A\d+\z/) && value.to_i==item.lock_version
  end
  def validate_assignee!(item)
    return unless item.assignee_id
    candidate=User.includes(:role,:additional_roles).find_by(id:item.assignee_id,is_active:true)
    raise Administration::Rejected.new('Choose an active authorized administrator.',:unprocessable_entity) unless candidate&.platform_admin? && candidate.management_permission?('system.manage')
    raise Administration::Rejected.new('Restricted inquiries require a Super Admin assignee.',:unprocessable_entity) if item.restricted_contact? && !candidate.super_admin?
  end
  def audit_view(item)
    Administration.audit!(current_user,'contact.restricted_viewed',item,{}) if item.restricted_contact?
  end
  def filtered_scope
    scope=visible
    {'category'=>PublicInquiry::CATEGORIES,'status'=>PublicInquiry::CONTACT_STATUSES,'priority'=>PublicInquiry::CONTACT_PRIORITIES}.each do |key,allowed|
      next if params[key].blank?
      raise Administration::Rejected.new("Invalid #{key}",:unprocessable_entity) unless allowed.include?(params[key])
      scope=scope.where((key=='status' ? :workflow_status : key)=>params[key])
    end
    if params[:assignee].present?
      scope=params[:assignee]=='unassigned' ? scope.where(assignee_id:nil) : scope.where(assignee_id:number(:assignee,0,1..2147483647))
    end
    if params[:q].present?
      text=params[:q].to_s.strip.first(150);q="%#{PublicInquiry.sanitize_sql_like(text)}%"
      number=text.delete_prefix('#').sub(/\ACT-/i,'').to_i
      scope=scope.where('name ILIKE :q OR email ILIKE :q OR subject ILIKE :q OR reference ILIKE :q OR id = :id',q:q,id:number)
    end
    %w[from to].each do |key|
      next if params[key].blank?
      date=Date.iso8601(params[key]);scope=key=='from' ? scope.where(created_at:date.beginning_of_day..) : scope.where(created_at:..date.end_of_day)
    end
    scope
  rescue Date::Error,TypeError
    raise Administration::Rejected.new('Use valid dates in YYYY-MM-DD format.',:unprocessable_entity)
  end
  def ordered(scope)
    raise Administration::Rejected.new('Choose newest or oldest order.',:unprocessable_entity) if params[:sort].present? && !%w[newest oldest].include?(params[:sort])
    scope.order(created_at:params[:sort]=='oldest' ? :asc : :desc,id:params[:sort]=='oldest' ? :asc : :desc)
  end
  def number(key,default,allowed)
    value=params.fetch(key,default).to_s
    raise Administration::Rejected.new("Invalid #{key}",:unprocessable_entity) unless value.match?(/\A\d+\z/) && allowed.include?(value.to_i)
    value.to_i
  end
  def safe_csv(value)
    text=value.to_s
    text.match?(/\A(?:\s*[=+\-@]|[\t\r\n])/) ? "'#{text}" : text
  end
end
