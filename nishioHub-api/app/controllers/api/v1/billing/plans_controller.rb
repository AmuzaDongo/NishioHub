class Api::V1::Billing::PlansController < ApplicationController
  def offering
    type=params[:source_type].to_s
    raise ActiveRecord::RecordNotFound unless %w[PlatformProgram PlatformResource Event].include?(type)
    row=Billing::Offering.find_by(source_type:type,source_id:params[:source_id],published:true)
    visible=if row
      source=row.source
      case source
      when PlatformProgram then source.status=='active'
      when PlatformResource then source.published?&&!source.archived?&&source.deleted_at.nil?&&source.visibility=='platform'
      when Event then source.status=='published'
      end
    end
    row=nil unless visible
    paid=row && current_user && Billing::Order.where(source:row,beneficiary:current_user,status:'paid').exists?
    response.headers['Cache-Control']='private, no-store'
    render json:{offering:row&.as_json(only:%i[id title amount currency policy]),paid:!!paid}
  end
  def index
    response.headers['Cache-Control']='no-store'
    catalog=Billing::Plan.where(published:true).includes(:prices).to_a.sort_by{|plan|[plan.presentation.fetch('position',500),plan.id]}
    rows=catalog.map do |plan|
      prices=plan.prices.select{|price|price.active&&price.effective_at<=Time.current}.sort_by{|price|[price.effective_at,price.id]}.reverse.uniq{|price|[price.months,price.currency,price.eligibility]}
      plan.as_json(only:%i[id name audience features seat_limit presentation]).merge(prices:prices.map{|price|price.as_json(only:%i[id amount currency months eligibility])})
    end
    category_rates=rows.select{|plan|plan['audience']=='individual'}.flat_map{|plan|plan[:prices]}.select{|price|price['months']==1 && price['eligibility']!='all'}.group_by{|price|[price['eligibility'],price['currency']]}.map do |(category,currency),prices|
      {category:category,currency:currency,amount:prices.map{|price|price['amount']}.min}
    end
    services=Service.active.joins(mentor: :mentor_profile).where(mentor_id:User.with_role('mentor').select(:id),users:{is_active:true},mentor_profiles:{is_published:true}).where('services.price > 0').includes(mentor: :mentor_profile).select('DISTINCT ON (mentor_profiles.currency) services.*').order('mentor_profiles.currency','services.price','services.id').filter_map do |service|
      currency=service.mentor.mentor_profile.currency
      next unless Payments::Money::CURRENCIES.include?(currency)
      {kind:'mentorship',currency:currency,amount:Payments::Money.minor(service.price,currency),path:"/mentors/#{service.mentor_id}",title:service.title,source_id:service.id,unit:'session'}
    end
    {'PlatformProgram'=>['programs','/programs'], 'Event'=>['events','/community-events'], 'PlatformResource'=>['resources','/learn']}.each do |type,(kind,path)|
      source=case type
        when 'PlatformProgram' then PlatformProgram.active
        when 'Event' then Event.where(status:'published').where('ends_at > ?',Time.current)
        else PlatformResource.kept.where(published:true,archived:false,visibility:'platform')
      end
      Billing::Offering.where(source_type:type,source_id:source.select(:id),published:true).where('amount > 0').select('DISTINCT ON (currency) billing_offerings.*').order(:currency,:amount,:id).each do |offering|
        services<<{kind:kind,currency:offering.currency,amount:offering.amount,path:"#{path}/#{offering.source_id}",title:offering.title,source_id:offering.source_id,unit:kind.singularize}
      end
    end
    render json:{plans:rows,learner_pricing:category_rates,paid_services:services,gateway:Payments::Pesapal::Configuration.status}
  end
end
