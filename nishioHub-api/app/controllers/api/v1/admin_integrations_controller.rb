class Api::V1::AdminIntegrationsController < ApplicationController
  before_action :require_admin!
  before_action ->{Administration.authorize!(current_user,'dashboard.read')}
  before_action {response.headers['Cache-Control']='private, no-store'}
  def index
    rows=PlatformIntegration.all.index_by(&:provider_key)
    items=IntegrationCatalog.all.map{|provider|serialize(provider,rows[provider[:key]])}
    category=params[:category].presence||'all'
    raise Administration::Rejected.new('Choose a valid integration category',:unprocessable_entity) unless (['all']+IntegrationCatalog::CATEGORIES).include?(category)
    q=params[:q].to_s.first(150).strip.downcase
    filtered=items.select{|i|(category=='all'||i[:category]==category)&&(q.blank?||[i[:name],i[:description],i[:label]].join(' ').downcase.include?(q))}
    render json:{items:filtered,stats:{total:items.size,active:items.count{|i|i[:status]=='active'},paused:items.count{|i|i[:status]=='paused'},attention:items.count{|i|i[:status]=='attention'},available:items.count{|i|i[:status]=='available'}},categories:IntegrationCatalog::CATEGORIES.map{|key|{key:key,count:items.count{|i|i[:category]==key}}},activity:log_scope.order(id: :desc).limit(6).map{|log|serialize_log(log)},capabilities:{manage:current_user.management_permission?('system.manage'),register:current_user.super_admin?}}
  end
  def update
    provider=IntegrationCatalog.find!(params[:key])
    if provider[:key]=='mailtrap'
      return update_mailtrap(provider)
    end
    source=params.require(:integration)
    raise Administration::Rejected.new('Integration must be an object',:unprocessable_entity) unless source.is_a?(ActionController::Parameters)
    incoming=source[:credentials]
    raise Administration::Rejected.new('Credentials must be an object',:unprocessable_entity) unless incoming.is_a?(ActionController::Parameters)
    fields=provider[:fields].map{|f|f[:key]}
    raise Administration::Rejected.new('Unknown credential fields',:unprocessable_entity) if (incoming.keys-fields).any?
    record=nil
    write do
      record=PlatformIntegration.lock.find_or_initialize_by(provider_key:provider[:key]);revision!(record,source[:lock_version])
      values=record.credentials
      incoming.each_pair do |key,value|
        unless value.is_a?(String)&&value.bytesize<=8192&&!value.match?(/[\r\n\u0000]/)
          raise Administration::Rejected.new('Credentials must be text without line breaks, up to 8 KB per field',:unprocessable_entity)
        end
        values[key]=value.strip if value.present?
      end
      raise Administration::Rejected.new('Complete all required credential fields',:unprocessable_entity) unless provider[:fields].all?{|field|field[:required]==false || values[field[:key]].present?}
      record.credentials=values.slice(*fields);record.environment=source[:environment] if source.key?(:environment)
      record.verified=false;record.last_checked_at=nil;record.last_attempt_at=nil;record.last_http_status=nil;record.last_message='Credentials saved. Run a connection check.';record.updated_by=current_user
      record.save!;log!(record,'configured','success','Integration credentials configured.')
    end
    render json:serialize(provider,record)
  rescue ActiveSupport::MessageEncryptor::InvalidMessage
    render_error('Stored credentials cannot be opened. Disconnect and reconnect this integration.',:unprocessable_entity)
  end
  def change
    provider=IntegrationCatalog.find!(params[:key]);record=nil
    command=params[:action_name]
    raise Administration::Rejected.new('Choose pause or resume',:unprocessable_entity) unless %w[pause resume].include?(command)
    write do
      record=integration_record(provider);revision!(record,params[:lock_version])
      raise Administration::Rejected.new('Connect this integration first',:unprocessable_entity) unless record.configured?
      record.paused=command=='pause';record.verified=false if command=='resume';record.updated_by=current_user;record.save!
      log!(record,command,'success',command=='pause' ? 'Integration paused.' : 'Integration resumed. Run a connection check.')
    end
    EmailMaintenanceJob.perform_later if provider[:key]=='mailtrap' && command=='resume'
    render json:serialize(provider,record)
  end
  def disconnect
    provider=IntegrationCatalog.find!(params[:key]);record=nil
    write do
      record=integration_record(provider);revision!(record,params[:lock_version])
      record.credentials={};record.paused=provider[:key]=='mailtrap';record.verified=false;record.last_checked_at=nil;record.last_attempt_at=nil;record.last_message=nil;record.last_http_status=nil;record.updated_by=current_user;record.save!
      log!(record,'disconnected','warning',provider[:key]=='mailtrap' ? 'Stored SMTP settings removed and sending disabled. Environment fallback was not changed.' : 'Integration disconnected and stored credentials removed.')
    end
    render json:serialize(provider,record)
  end
  def check
    provider=IntegrationCatalog.find!(params[:key]);record=nil;snapshot=nil;environment=nil;revision=nil
    raise Administration::Rejected.new('This custom integration has no installed connector. Its configuration can be stored, but provider access cannot be verified yet.',:unprocessable_entity) if provider[:custom]
    write do
      record=integration_record(provider);revision!(record,params[:lock_version])
      raise Administration::Rejected.new('Connect and resume this integration before checking it',:unprocessable_entity) unless record.configured?&&!record.paused?
      if record.last_attempt_at&&record.last_attempt_at>30.seconds.ago
        raise Administration::Rejected.new('Wait 30 seconds between connection checks',:too_many_requests)
      end
      snapshot=provider[:key]=='mailtrap' ? MailtrapConnection.settings : record.credentials
      record.credentials=record.credentials.merge('configuration_fingerprint'=>MailtrapConnection.fingerprint) if provider[:key]=='mailtrap'
      environment=record.environment
      record.verified=false if provider[:key]=='mailtrap'
      record.update!(last_attempt_at:Time.current);revision=record.lock_version
    end
    result=IntegrationProbe.call(provider[:key],snapshot,environment)
    write do
      record.reload.lock!;revision!(record,revision)
      if provider[:key]=='mailtrap' && record.credentials['configuration_fingerprint']!=MailtrapConnection.fingerprint
        raise Administration::Rejected.new('Mailtrap configuration changed during the check. Check again.',:conflict)
      end
      record.update!(verified:result[:success],last_checked_at:Time.current,last_http_status:result[:http_status],last_message:result[:message],updated_by:current_user)
      log!(record,'checked',result[:success] ? 'success' : 'error',result[:message],result[:http_status])
    end
    render json:serialize(provider,record)
  rescue ActiveSupport::MessageEncryptor::InvalidMessage
    render_error('Stored credentials cannot be opened. Disconnect and reconnect this integration.',:unprocessable_entity)
  end
  def test_email
    provider=IntegrationCatalog.find!(params[:key])
    return render_error('Test delivery is available for Mailtrap only',:unprocessable_entity) unless provider[:key]=='mailtrap'
    delivery=nil
    write do
      raise Administration::Rejected.new('Configure and resume Mailtrap before sending a test.',:unprocessable_entity) unless MailtrapConnection.configured? && !MailIdentity.paused?
      raise Administration::Rejected.new('Test email limit reached. Try again later.',:too_many_requests) unless EmailRequestLimit.allow?("email-test:#{current_user.id}",limit:3)
      delivery=EmailDelivery.record!(event:'test',recipient:current_user.email,user:current_user,key:"integration-mailtrap-test-#{current_user.id}-#{SecureRandom.uuid}")
      record=PlatformIntegration.find_or_create_by!(provider_key:'mailtrap'){|row|row.environment=MailtrapConnection.environment}
      log!(record,'test_queued','success','Mailtrap test email queued to the requesting administrator.')
    end
    render json:{id:delivery.id,detail:'Test email queued to your account. Check the delivery logs for its outcome.'},status: :accepted
  end
  def logs
    page=number(:page,1,1..10000);size=number(:per_page,10,[10,25,50]);scope=log_scope.order(id: :desc);total=scope.count
    render json:{items:scope.limit(size).offset((page-1)*size).map{|log|serialize_log(log)},meta:{page:page,per_page:size,total:total,total_pages:(total/size.to_f).ceil}}
  end
  def create
    raise Administration::Rejected,'Only a Super Admin can register integrations' unless current_user.super_admin?
    source=params.require(:definition)
    raise Administration::Rejected.new('Choose a unique integration key',:unprocessable_entity) if IntegrationCatalog.all.any?{|provider|provider[:key]==source[:provider_key]}
    row=nil
    write do
      row=IntegrationDefinition.create!(source.permit(:provider_key,:name,:category,:label,:description,:docs_url,fields:[:key,:label,:secret,:required]).to_h.merge(updated_by:current_user))
      Administration.audit!(current_user,'integration.registered',row,{provider:row.provider_key})
    end
    render json:serialize(row.catalog_entry,nil),status: :created
  end
  private
  def update_mailtrap(provider)
    raise Administration::Rejected,'Only a Super Admin can change SMTP credentials' unless current_user.super_admin?
    source=params.require(:integration)
    incoming=source.require(:credentials)
    allowed=IntegrationCatalog::MAILTRAP_FIELDS.map{|field|field[:key]}
    raise Administration::Rejected.new('Credentials must be an object with supported SMTP fields',:unprocessable_entity) unless incoming.is_a?(ActionController::Parameters) && (incoming.keys-allowed).empty?
    record=nil
    write do
      record=PlatformIntegration.lock.find_or_initialize_by(provider_key:'mailtrap');revision!(record,source[:lock_version])
      values=record.credentials
      incoming.each_pair do |key,value|
        raise Administration::Rejected.new('SMTP fields must be text without line breaks',:unprocessable_entity) unless value.is_a?(String)&&value.bytesize<=8192&&!value.match?(/[\r\n\u0000]/)
        values[key]=value if value.present?
      end
      raise Administration::Rejected.new('Complete SMTP host, port, username and password',:unprocessable_entity) unless IntegrationCatalog::MAILTRAP_FIELDS.all?{|field|field[:required]==false||values[field[:key]].present?}
      smtp=MailtrapConnection.settings(overrides:values)
      values['smtp_host']=smtp[:address];values['smtp_port']=smtp[:port].to_s
      record.credentials=values.except('configuration_fingerprint')
      record.environment=values['smtp_host']=='sandbox.smtp.mailtrap.io' ? 'sandbox' : 'live'
      record.assign_attributes(verified:false,last_checked_at:nil,last_attempt_at:nil,last_http_status:nil,last_message:'SMTP settings saved. Run Check SMTP Connection.',updated_by:current_user)
      record.save!;log!(record,'configured','success','Encrypted SMTP settings updated.')
    end
    render json:serialize(provider,record)
  rescue MailtrapConnection::ConfigurationError=>error
    render_error(error.message,:unprocessable_entity)
  end
  def write
    Administration.transaction do
      current_user.reload;raise Administration::Rejected,'Account is inactive' unless current_user.is_active?
      Administration.authorize!(current_user,'dashboard.read');Administration.authorize!(current_user,'system.manage');authorize_payment_configuration!;yield
    end
  end
  def authorize_payment_configuration!
    category = params[:key].present? ? IntegrationCatalog.find!(params[:key])[:category] : params.dig(:definition,:category)
    return unless category=='payments'
    Payments::Policy.authorize!(current_user,'finance.gateway')
    raise Administration::Rejected,'Payment-provider configuration requires a adult administrator' unless Payments::Policy.adult?(current_user)
  end
  def revision!(record,value)
    if record.persisted?
      unless value.to_s.match?(/\A\d+\z/)&&value.to_i==record.lock_version
        raise Administration::Rejected.new('This integration changed. Reload it before saving.',:conflict)
      end
    elsif !value.nil?
      raise Administration::Rejected.new('Reload the latest integration before saving',:conflict)
    end
  end
  def integration_record(provider)
    return PlatformIntegration.lock.find_by!(provider_key:provider[:key]) unless provider[:key]=='mailtrap'
    record=PlatformIntegration.lock.find_or_initialize_by(provider_key:'mailtrap')
    record.environment=MailtrapConnection.environment
    record
  end
  def mailtrap_runtime
    worker=EmailWorkerStatus.snapshot
    presence=MailtrapConnection.presence
    {application_environment:Rails.env.to_s,required_smtp_host:MailtrapConnection.required_host,configuration_error:MailtrapConnection.configuration_error,configured:MailtrapConnection.configured?,paused:MailIdentity.paused?,smtp_host:MailtrapConnection.environment=='sandbox' ? 'sandbox.smtp.mailtrap.io' : 'live.smtp.mailtrap.io',
      smtp_port:(MailtrapConnection.configured? ? MailtrapConnection.settings[:port] : 587),username_present:presence[:username_present],password_present:presence[:password_present],
      webhook_configured:MailtrapConnection.webhook_secret.present?,worker_active:worker[:worker_active],worker_status:worker[:worker_status],
      queued:EmailDelivery.where(status:%w[pending queued deferred]).count,last_accepted_at:EmailDelivery.maximum(:sent_at)&.iso8601,
      last_delivered_at:EmailDelivery.maximum(:delivered_at)&.iso8601,from:MailIdentity::INFO,support:MailIdentity::SUPPORT,reply_to:MailIdentity::SUPPORT}
  end
  def serialize(provider,record)
    if provider[:key]=='mailtrap'
      record ||= PlatformIntegration.new(provider_key:'mailtrap',environment:MailtrapConnection.environment)
      return provider.merge(fields:current_user.super_admin? ? IntegrationCatalog::MAILTRAP_FIELDS : [],management_mode:MailtrapConnection.dashboard_managed? ? 'dashboard' : 'server',runtime:mailtrap_runtime,status:record.status,environment:MailtrapConnection.environment,lock_version:record.persisted? ? record.lock_version : nil,
        credential_fields:credential_keys(record,IntegrationCatalog::MAILTRAP_FIELDS),last_checked_at:record.last_checked_at&.iso8601,last_message:record.last_message,last_http_status:nil,updated_at:record.updated_at&.iso8601,updated_by:record.updated_by&.full_name)
    end
    can_manage=current_user.management_permission?('system.manage') && (provider[:category]!='payments' || (current_user.management_permission?('finance.gateway') && Payments::Policy.adult?(current_user)))
    provider.merge(can_manage:can_manage,status:record&.status||'available',environment:record&.environment||'live',lock_version:record&.lock_version,
      credential_fields:credential_keys(record,provider[:fields]),last_checked_at:record&.last_checked_at&.iso8601,last_message:record&.last_message,last_http_status:record&.last_http_status,
      updated_at:record&.updated_at&.iso8601,updated_by:record&.updated_by&.full_name)
  end
  def credential_keys(record,fields)
    (record&.credentials || {}).keys & fields.map{|field|field[:key]}
  rescue ActiveSupport::MessageEncryptor::InvalidMessage
    []
  end
  def log!(record,action,outcome,message,http_status=nil)
    IntegrationLog.create!(provider_key:record.provider_key,action:action,outcome:outcome,message:message,http_status:http_status,actor:current_user,actor_name:current_user.full_name)
    Administration.audit!(current_user,"integration.#{action}",record,{provider:record.provider_key,environment:record.environment,outcome:outcome})
  end
  def serialize_log(log) = log.as_json(only:%i[id provider_key action outcome message http_status actor_name created_at])
  def log_scope
    scope=IntegrationLog.all
    if params[:provider].present?
      IntegrationCatalog.find!(params[:provider]);scope=scope.where(provider_key:params[:provider])
    end
    if params[:outcome].present?
      raise Administration::Rejected.new('Choose a valid log outcome',:unprocessable_entity) unless %w[success warning error].include?(params[:outcome])
      scope=scope.where(outcome:params[:outcome])
    end
    scope
  end
  def number(key,default,allowed)
    raw=params.fetch(key,default).to_s
    raise Administration::Rejected.new("Invalid #{key}",:unprocessable_entity) unless raw.match?(/\A\d+\z/)&&allowed.include?(raw.to_i)
    raw.to_i
  end
end
