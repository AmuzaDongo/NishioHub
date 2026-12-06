require 'test_helper'
class Api::V1::PricingCatalogTest < ActionDispatch::IntegrationTest
  setup do
    @plan=Billing::Plan.create!(name:'NishioHub Plus',audience:'individual',published:true,features:['premium_resources'],presentation:{subtitle:'Learn more, grow faster',tone:'soft',feature_labels:{premium_resources:'Premium learning resources'}})
    @old=@plan.prices.create!(amount:12000,currency:'UGX',months:1,effective_at:2.days.ago)
    @current=@plan.prices.create!(amount:10000,currency:'UGX',months:1,effective_at:1.day.ago)
    @annual=@plan.prices.create!(amount:100000,currency:'UGX',months:12,effective_at:1.day.ago)
    @category=@plan.prices.create!(amount:5000,currency:'UGX',months:1,eligibility:'primary',effective_at:1.day.ago)
  end
  test 'public catalog contains published plans current prices and configured display copy' do
    hidden=Billing::Plan.create!(name:'Private unpublished offer',published:false)
    @plan.prices.create!(amount:500,currency:'UGX',months:1,effective_at:1.day.from_now)
    archived=@plan.prices.create!(amount:1,currency:'USD',months:1,effective_at:1.day.ago,active:false)
    get '/api/v1/billing/plans'
    assert_response :ok
    data=response.parsed_body
    assert_equal [@plan.id],data['plans'].map{|row|row['id']}
    prices=data['plans'][0]['prices']
    assert_equal [@current.id,@annual.id,@category.id].sort,prices.map{|row|row['id']}.sort
    assert_not_includes prices.map{|row|row['id']},archived.id
    assert_equal 'Premium learning resources',data.dig('plans',0,'presentation','feature_labels','premium_resources')
    assert_equal [{'category'=>'primary','currency'=>'UGX','amount'=>5000}],data['learner_pricing']
    assert_not_includes response.body,'consumer_secret'
  end
  test 'advertised service starting prices come only from current public offerings' do
    mentor=create_mentor(email:'pricing-public@example.test');mentor.mentor_profile.update!(currency:'UGX')
    create_service(mentor:mentor,price:15000)
    program=PlatformProgram.create!(title:'Published learning program',status:'active')
    Billing::Offering.create!(source:program,title:program.title,amount:20000,currency:'UGX',published:true)
    private_program=PlatformProgram.create!(title:'Draft program',status:'draft')
    Billing::Offering.create!(source:private_program,title:private_program.title,amount:1,currency:'UGX',published:true)
    get '/api/v1/billing/plans'
    assert_response :ok
    services=response.parsed_body['paid_services']
    assert_equal 15000,services.find{|row|row['kind']=='mentorship'}['amount']
    assert_equal 20000,services.find{|row|row['kind']=='programs'}['amount']
  end
  test 'learner rates refresh from current published category price versions' do
    get '/api/v1/billing/plans'
    assert_equal 5000, response.parsed_body['learner_pricing'].find{|row|row['category']=='primary'}['amount']
    @plan.prices.create!(amount:6500,currency:'UGX',months:1,eligibility:'primary',effective_at:Time.current)
    @plan.prices.create!(amount:25,currency:'USD',months:1,eligibility:'primary',effective_at:Time.current)
    @plan.prices.create!(amount:100,currency:'UGX',months:12,eligibility:'secondary',effective_at:Time.current)
    get '/api/v1/billing/plans'
    rates=response.parsed_body['learner_pricing']
    assert_equal 6500,rates.find{|row|row['category']=='primary'&&row['currency']=='UGX'}['amount']
    assert_equal 25,rates.find{|row|row['category']=='primary'&&row['currency']=='USD'}['amount']
    assert_not rates.any?{|row|row['category']=='secondary'}
    @plan.update!(published:false)
    get '/api/v1/billing/plans'
    assert_empty response.parsed_body['learner_pricing']
  end
  test 'service starting prices link to real public products and disappear when unpublished' do
    mentor=create_mentor(email:'pricing-live-service@example.test')
    mentor.mentor_profile.update!(currency:'UGX')
    service=create_service(mentor:mentor,price:17000)
    program=PlatformProgram.create!(title:'Live Paid Program',status:'active')
    offering=Billing::Offering.create!(source:program,title:program.title,amount:22000,currency:'UGX',published:true)
    get '/api/v1/billing/plans'
    services=response.parsed_body['paid_services']
    mentorship=services.find{|row|row['kind']=='mentorship'}
    assert_equal 17000,mentorship['amount']
    assert_equal "/mentors/#{mentor.id}",mentorship['path']
    assert_equal service.title,mentorship['title']
    assert_equal "/programs/#{program.id}",services.find{|row|row['kind']=='programs'}['path']
    offering.update!(amount:26000)
    get '/api/v1/billing/plans'
    assert_equal 26000,response.parsed_body['paid_services'].find{|row|row['kind']=='programs'}['amount']
    mentor.mentor_profile.update!(is_published:false)
    offering.update!(published:false)
    get '/api/v1/billing/plans'
    assert_empty response.parsed_body['paid_services']
  end
  test 'a superseded price cannot be selected for a new membership order' do
    payer=create_mentor(email:'pricing-payer@example.test')
    assert_raises(Administration::Rejected){Payments::CreateOrder.call(actor:payer,kind:'membership',id:@old.id,key:SecureRandom.uuid)}
    assert_nothing_raised{Payments::CreateOrder.call(actor:payer,kind:'membership',id:@current.id,key:SecureRandom.uuid)}
  end
  test 'display copy rejects unknown feature claims and unbounded metadata' do
    @plan.presentation={feature_labels:{invented_benefit:'An unsupported benefit'}}
    assert_not @plan.valid?
    @plan.presentation={tone:'unexpected'}
    assert_not @plan.valid?
  end
end
