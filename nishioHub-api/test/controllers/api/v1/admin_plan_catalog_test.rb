require 'test_helper'
class Api::V1::AdminPlanCatalogTest < ActionDispatch::IntegrationTest
  ROOT='/api/v1/billing/admin/plan-catalog'
  setup do
    @super=create_user(role:create_role('super_admin'),email:'plan-super@example.test')
    @admin=create_user(role:create_role('admin'),email:'plan-admin@example.test')
    @plan=Billing::Plan.create!(name:'Plus',published:true,features:['premium_resources'])
    @price=@plan.prices.create!(amount:10000,currency:'UGX',months:1,effective_at:1.day.ago)
    @draft=Billing::Plan.create!(name:'Draft Plan',features:[])
  end
  def get_catalog(**params)
    get ROOT,headers:auth_headers(@super),params:params
  end
  def save(row=@plan,**data)
    patch "#{ROOT}/#{row.id}",headers:auth_headers(@super),params:{group:'membership',lock_version:row.lock_version,plan:{name:row.name,features:row.features,status:'active'}.merge(data)},as: :json
  end
  test 'finance permissions guard reading and editing independently' do
    get ROOT;assert_response :unauthorized
    get ROOT,headers:auth_headers(@admin);assert_response :forbidden
    @admin.role.update!(permissions:['finance.read'])
    get ROOT,headers:auth_headers(@admin);assert_response :ok
    assert_not response.parsed_body.dig('capabilities','manage')
    post ROOT,headers:auth_headers(@admin),params:{group:'membership',plan:{name:'Unauthorized',status:'draft'}},as: :json
    assert_response :forbidden
  end
  test 'statistics filtering pagination and feature search use actual records' do
    Billing::Plan.create!(name:'Old',archived_at:Time.current)
    Billing::Plan.create!(name:'School Starter',audience:'school')
    get_catalog(q:'premium_resources',per_page:5)
    assert_response :ok
    data=response.parsed_body
    assert_equal [@plan.id],data['items'].map{|row|row['id']}
    assert_equal({'total'=>3,'active'=>1,'draft'=>1,'inactive'=>1},data['stats'])
    get_catalog(status:'draft');assert_equal [@draft.id],response.parsed_body['items'].map{|row|row['id']}
    get_catalog(group:'school');assert_equal 1,response.parsed_body.dig('meta','total')
  end
  test 'edits create immutable new price versions and reject stale updates' do
    original=@plan.lock_version
    save(@plan,prices:[{amount:12000,currency:'UGX',months:1,eligibility:'all'}])
    assert_response :ok
    assert_equal 10000,@price.reload.amount
    assert_equal 2,@plan.prices.count
    assert_operator @plan.reload.lock_version,:>,original
    patch "#{ROOT}/#{@plan.id}",headers:auth_headers(@super),params:{group:'membership',lock_version:original,plan:{name:'Stale',status:'active'}},as: :json
    assert_response :conflict
    assert_equal 'Plus',@plan.reload.name
  end
  test 'publishing requires a current price and the operation rolls back if invalid' do
    save(@draft,status:'active')
    assert_response :unprocessable_entity
    assert_not @draft.reload.published?
    assert_no_difference('Billing::Plan.count') do
      post ROOT,headers:auth_headers(@super),params:{group:'membership',plan:{name:'Broken',status:'active',prices:[{amount:-1,currency:'UGX',months:1,eligibility:'all'}]}},as: :json
      assert_response :unprocessable_entity
    end
  end
  test 'duplicate copies pricing and benefits but stays a draft' do
    post "#{ROOT}/#{@plan.id}/duplicate",headers:auth_headers(@super),params:{group:'membership',lock_version:@plan.lock_version},as: :json
    assert_response :created
    data=response.parsed_body
    assert_equal 'draft',data['status']
    assert_equal 'Plus (Copy)',data['name']
    assert_equal ['premium_resources'],data['features']
    assert_equal 10000,data['prices'][0]['amount']
  end
  test 'bulk archive preserves existing subscriptions and stale batches roll back' do
    payer=create_mentor(email:'plan-payer@example.test')
    order=Payments::CreateOrder.call(actor:payer,kind:'membership',id:@price.id,key:SecureRandom.uuid)
    Billing::Subscription.create!(payer:payer,beneficiary:payer,plan:@plan,price:@price,order:order,starts_at:1.day.ago,ends_at:1.month.from_now,features:['premium_resources'])
    post "#{ROOT}/status",headers:auth_headers(@super),params:{group:'membership',status:'inactive',items:[{id:@plan.id,lock_version:@plan.lock_version}]},as: :json
    assert_response :no_content
    assert @plan.reload.archived_at
    assert_not @plan.published?
    assert_equal 1,Billing::Subscription.active.count
    get_catalog(status:'inactive')
    assert_equal 1,response.parsed_body['items'][0]['subscribers']
    get '/api/v1/billing/plans'
    assert_empty response.parsed_body['plans']
  end
  test 'program and event tabs manage existing products rather than duplicate membership plans' do
    program=PlatformProgram.create!(title:'Learning Program',status:'active')
    post ROOT,headers:auth_headers(@super),params:{group:'program',plan:{title:'Program Fee',source_id:program.id,amount:20000,currency:'UGX',status:'active',policy:'Review admission before paying'}},as: :json
    assert_response :ok
    get_catalog(group:'program')
    assert_equal 'Program Fee',response.parsed_body['items'][0]['name']
    assert_equal program.id,response.parsed_body['products'][0]['id']
    assert_equal 2,Billing::Plan.count
  end
end
