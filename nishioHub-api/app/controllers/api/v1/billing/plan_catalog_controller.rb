class Api::V1::Billing::PlanCatalogController < ApplicationController
  before_action :authenticate_user!
  before_action {Payments::Policy.authorize!(current_user)}
  before_action {response.headers['Cache-Control']='private, no-store'}
  GROUPS=%w[membership school organization program event].freeze
  def index
    group=params.fetch(:group,'membership');reject!('Choose a valid plan category') unless GROUPS.include?(group)
    base=catalog(group);scope=base
    q=params[:q].to_s.strip.first(150)
    if q.present?
      pattern="%#{ApplicationRecord.sanitize_sql_like(q)}%"
      scope=group.in?(%w[program event]) ? scope.where('title ILIKE ?',pattern) : scope.where('name ILIKE :q OR features::text ILIKE :q OR presentation::text ILIKE :q',q:pattern)
    end
    if params[:status].present?
      reject!('Choose a valid status') unless %w[active draft inactive].include?(params[:status])
      scope=scope.where(params[:status]=='active' ? {published:true} : params[:status]=='draft' ? {published:false,archived_at:nil} : {published:false}).then{|rows|params[:status]=='inactive' ? rows.where.not(archived_at:nil) : rows}
    end
    if params[:months].present?
      reject!('Billing intervals apply to membership plans') if group.in?(%w[program event])
      months=number(:months,1,1..120)
      scope=scope.where(id:Billing::Price.where(active:true,months:months).where('effective_at <= ?',Time.current).select(:plan_id))
    end
    total=scope.count;size=number(:per_page,5,[5,10,20]);page=[number(:page,1,1..100000),[(total/size.to_f).ceil,1].max].min
    records=scope.order(updated_at: :desc,id: :desc).offset((page-1)*size).limit(size).to_a
    highlights=base.where(published:true).order(:id).limit(3).to_a
    rows=records+highlights
    counts=group.in?(%w[program event]) ? {} : Billing::Subscription.active.where(plan_id:rows.map(&:id)).group(:plan_id).distinct.count(:beneficiary_id)
    render json:{items:records.map{|row|serialize(row,counts)},highlights:highlights.map{|row|serialize(row,counts)},meta:{page:page,per_page:size,total:total,total_pages:(total/size.to_f).ceil},stats:{total:base.count,active:base.where(published:true).count,draft:base.where(published:false,archived_at:nil).count,inactive:base.where(published:false).where.not(archived_at:nil).count},capabilities:{manage:current_user.management_permission?('finance.configure')},products:group.in?(%w[program event]) ? (group=='program' ? PlatformProgram : Event).order(:title).limit(500).as_json(only:%i[id title status]) : []}
  end
  def save
    write do
      group=params.require(:group);reject!('Choose a valid plan category') unless GROUPS.include?(group)
      row=params[:id] ? catalog(group).lock.find(params[:id]) : group.in?(%w[program event]) ? Billing::Offering.new(source_type:group=='program' ? 'PlatformProgram' : 'Event') : Billing::Plan.new
      revision!(row) if row.persisted?
      source=params.require(:plan)
      reject!('Plan must be an object') unless source.is_a?(ActionController::Parameters)
      status=source.fetch(:status,'draft');reject!('Choose a valid status') unless %w[active draft inactive].include?(status)
      if row.is_a?(Billing::Plan)
        attrs=source.permit(:name,:seat_limit,features:[],presentation:[:subtitle,:badge,:tone,:position,{feature_labels:{}}]).to_h
        attrs['seat_limit']=nil if attrs['seat_limit'].blank?
        audience=group=='membership' ? 'individual' : group=='organization' ? 'organization' : source.fetch(:audience,'school')
        reject!('Choose school or university') if group=='school'&&!%w[school university].include?(audience)
        row.assign_attributes(attrs.merge(audience:audience))
      else
        row.assign_attributes(source.permit(:title,:source_id,:amount,:currency,:policy))
      end
      row.assign_attributes(published:status=='active',archived_at:status=='inactive' ? (row.archived_at||Time.current) : nil)
      if row.is_a?(Billing::Plan)
        changes=source[:prices]
        reject!('Prices must be an array of at most 20 versions') if changes && (!changes.is_a?(Array)||changes.size>20)
        row.save!
        Array(changes).each do |price|
          reject!('Invalid price version') unless price.is_a?(ActionController::Parameters)
          data=price.permit(:amount,:currency,:months,:eligibility,:effective_at).to_h
          data['effective_at']=Time.current if data['effective_at'].blank?
          row.prices.create!(data)
        end
        row.touch if Array(changes).any?
        reject!('Publish at least one currently effective price or leave this plan as a draft') if row.published?&&!row.prices.where(active:true).where('effective_at <= ?',Time.current).exists?
      else
        row.save!
      end
      Payments::Policy.audit(current_user,'catalog.saved',row,{status:status})
      render json:serialize(row),status: :ok
    end
  end
  def duplicate
    write do
      source=find_row!.lock!;revision!(source)
      row=source.dup;row.published=false;row.archived_at=nil;row.lock_version=0
      reject!('Product pricing cannot be duplicated; edit the existing product price') if row.is_a?(Billing::Offering)
      row.name="#{source.name.first(88)} (Copy)";row.save!
      source.prices.where(active:true).each{|price|row.prices.create!(price.attributes.slice('amount','currency','months','eligibility','effective_at'))}
      Payments::Policy.audit(current_user,'catalog.duplicated',row,{source_id:source.id})
      render json:serialize(row),status: :created
    end
  end
  def bulk_status
    write do
      entries=params.require(:items);reject!('Choose 1 to 100 plans') unless entries.is_a?(Array)&&entries.size.between?(1,100)&&entries.all?{|entry|entry.is_a?(ActionController::Parameters)}
      status=params.require(:status);reject!('Choose active, draft or inactive') unless %w[active draft inactive].include?(status)
      group=params.require(:group);reject!('Choose a valid plan category') unless GROUPS.include?(group)
      reject!('Choose each plan once') unless entries.map{|entry|entry[:id].to_s}.uniq.size==entries.size
      entries.sort_by{|entry|entry[:id].to_i}.each do |entry|
        row=catalog(group).lock.find(entry[:id]);revision!(row,entry[:lock_version])
        if status=='active'&&row.is_a?(Billing::Plan)
          reject!('Every published plan needs a current price') unless row.prices.where(active:true).where('effective_at <= ?',Time.current).exists?
        end
        row.update!(published:status=='active',archived_at:status=='inactive' ? Time.current : nil)
        Payments::Policy.audit(current_user,'catalog.status_changed',row,{status:status})
      end
      head :no_content
    end
  end
  private
  def catalog(group)
    case group
    when 'membership' then Billing::Plan.where(audience:'individual').includes(:prices)
    when 'school' then Billing::Plan.where(audience:%w[school university]).includes(:prices)
    when 'organization' then Billing::Plan.where(audience:'organization').includes(:prices)
    when 'program' then Billing::Offering.where(source_type:'PlatformProgram').includes(:source)
    when 'event' then Billing::Offering.where(source_type:'Event').includes(:source)
    else reject!('Choose a valid plan category')
    end
  end
  def find_row! = catalog(params.require(:group)).find(params[:id])
  def serialize(row,counts={})
    data=row.as_json
    data['status']=row.published? ? 'active' : row.archived_at ? 'inactive' : 'draft'
    if row.is_a?(Billing::Plan)
      data['prices']=row.prices.sort_by{|price|[price.effective_at,price.id]}.reverse.as_json
      data['subscribers']=counts.fetch(row.id,0)
    else
      data['source_title']=row.source&.title
      data['subscribers']=Billing::Order.where(source:row,status:'paid').distinct.count(:beneficiary_id)
      data['prices']=[]
      data['features']=[]
      data['name']=row.title
      data['audience']=row.source_type=='PlatformProgram' ? 'program' : 'event'
      data['presentation']={}
    end
    data
  end
  def revision!(row,value=params[:lock_version])
    raise Administration::Rejected.new('This plan changed. Reload before saving.',:conflict) unless value.to_s.match?(/\A\d+\z/) && value.to_i==row.lock_version
  end
  def write
    Payments::Policy.authorize!(current_user,'finance.configure')
    Billing::Plan.transaction do
      current_user.reload;Payments::Policy.authorize!(current_user,'finance.configure');yield
    end
  end
  def number(key,default,allowed)
    value=params.fetch(key,default).to_s;reject!("Invalid #{key}") unless value.match?(/\A\d+\z/)&&allowed.include?(value.to_i);value.to_i
  end
  def reject!(message) = raise Administration::Rejected.new(message,:unprocessable_entity)
end
