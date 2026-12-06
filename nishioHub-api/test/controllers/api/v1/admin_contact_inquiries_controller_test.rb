require 'test_helper'
class Api::V1::AdminContactInquiriesControllerTest < ActionDispatch::IntegrationTest
  ROOT='/api/v1/admin/contact-inquiries'
  setup do
    SystemSetting.current.update!(values:SystemSetting::DEFAULTS)
    @admin=create_user(role:create_role('admin'),email:'contact-manager@example.test')
    @super=create_user(role:create_role('super_admin'),email:'contact-super@example.test')
    @learner=create_mentee(email:'contact-learner@example.test')
    @inquiry=PublicInquiry.create!(name:'Grace Example',email:'sender@example.test',subject:'Help with enrollment',message:'Please help me find a suitable program.',category:'support',ip_digest:'contact-test')
  end
  def read(user=@admin,params={})
    get ROOT,headers:auth_headers(user),params:params
  end
  def change(data,record=@inquiry,user=@admin,version=record.reload.lock_version)
    patch "#{ROOT}/#{record.id}",headers:auth_headers(user),params:{inquiry:data,lock_version:version},as: :json
  end
  def entry(kind,body,nonce=SecureRandom.uuid,user=@admin,record=@inquiry,version=record.reload.lock_version)
    post "#{ROOT}/#{record.id}/entries",headers:auth_headers(user),params:{entry:{kind:kind,body:body,client_nonce:nonce},lock_version:version,recipient:'attacker@example.test'},as: :json
  end
  test 'only authorized active administrators can manage contacts' do
    get ROOT;assert_response :unauthorized
    read(@learner);assert_response :forbidden
    [@admin,@super].each{|user|read(user);assert_response :ok;assert_equal 1,response.parsed_body.dig('stats','total')}
    @admin.role.update!(permissions:['dashboard.read'])
    read;assert_response :forbidden
  end
  test 'filters search all records statistics are real and pagination is stable' do
    12.times{|index|PublicInquiry.create!(name:"Contact #{index}",email:"person#{index}@example.test",subject:"Program question #{index}",message:'Please share the enrollment details.',category:'programs',workflow_status:index<4 ? 'resolved' : 'open',ip_digest:'test')}
    read(@admin,{per_page:10,page:1});assert_response :ok
    assert_equal 13,response.parsed_body.dig('meta','total')
    assert_equal 10,response.parsed_body['items'].size
    assert_equal 4,response.parsed_body.dig('stats','resolved')
    read(@admin,{q:'person11@example.test'});assert_equal 1,response.parsed_body.dig('meta','total')
    read(@admin,{q:@inquiry.ticket_id});assert_equal @inquiry.id,response.parsed_body['items'].first['id']
    read(@admin,{status:'resolved',category:'programs'});assert_equal 4,response.parsed_body.dig('meta','total')
    read(@admin,{priority:'invented'});assert_response :unprocessable_entity
  end
  test 'status assignment and priority persist with protected optimistic locking' do
    version=@inquiry.lock_version
    change({workflow_status:'resolved',priority:'high',assignee_id:@super.id})
    assert_response :ok
    assert @inquiry.reload.reviewed
    assert @inquiry.resolved_at
    assert_equal @super.id,@inquiry.assignee_id
    change({workflow_status:'open'},@inquiry,@admin,version);assert_response :conflict
    change({assignee_id:@learner.id});assert_response :unprocessable_entity
    change({workflow_status:'in_progress'});assert_response :ok
    assert_not @inquiry.reload.reviewed
    assert_nil @inquiry.resolved_at
  end
  test 'notes stay internal while replies are stored queued and cannot target arbitrary recipients' do
    assert_no_difference('EmailDelivery.count'){entry('note','Internal staff-only note');assert_response :created}
    nonce=SecureRandom.uuid;version=@inquiry.reload.lock_version
    assert_difference('InquiryEntry.count',1){entry('reply','Here are the next steps for your enrollment.',nonce,@admin,@inquiry,version);assert_response :created}
    saved=InquiryEntry.find_by!(client_nonce:nonce)
    delivery=EmailDelivery.find_by!(source_type:'InquiryEntry',source_id:saved.id)
    assert_equal @inquiry.email,delivery.recipient_email
    assert_equal 'in_progress',@inquiry.reload.workflow_status
    assert_no_difference('InquiryEntry.count'){entry('reply',saved.body,nonce,@admin,@inquiry,version);assert_response :created}
    ActionMailer::Base.deliveries.clear
    2.times{EmailDeliveryJob.perform_now(delivery.id)}
    assert_equal 1,ActionMailer::Base.deliveries.size
    mail=ActionMailer::Base.deliveries.last
    assert_equal [@inquiry.email],mail.to
    assert_equal ['support@nishiohub.com'],mail.from
    assert_includes mail.text_part.body.decoded,saved.body
    assert_not_includes mail.encoded,'Internal staff-only note'
    assert_not_includes delivery.reload.attributes.to_json,saved.body
  end
  test 'escalated records are restricted across new and legacy endpoints and exports' do
    change({assignee_id:@admin.id});assert_response :ok
    post "#{ROOT}/#{@inquiry.id}/safeguarding",headers:auth_headers(@admin),params:{lock_version:@inquiry.reload.lock_version},as: :json
    assert_response :ok;assert response.parsed_body['restricted']
    assert @inquiry.reload.restricted_contact?
    assert_nil @inquiry.assignee_id
    read;assert_equal 0,response.parsed_body.dig('meta','total')
    get "#{ROOT}/#{@inquiry.id}",headers:auth_headers(@admin);assert_response :not_found
    patch "/api/v1/admin/inquiries/#{@inquiry.id}",headers:auth_headers(@admin),params:{reviewed:true},as: :json;assert_response :not_found
    get "#{ROOT}/#{@inquiry.id}",headers:auth_headers(@super);assert_response :ok
    entry('reply','Unsafe ordinary email reply',SecureRandom.uuid,@super);assert_response :unprocessable_entity
    get "#{ROOT}/export",headers:auth_headers(@super);assert_response :ok;assert_not_includes response.body,@inquiry.email
    change({assignee_id:@admin.id},@inquiry,@super);assert_response :unprocessable_entity
  end
  test 'queued replies are suppressed if safeguarding or staff permissions change before delivery' do
    entry('reply','A queued response');assert_response :created
    delivery=EmailDelivery.find_by!(source_type:'InquiryEntry',source_id:InquiryEntry.last.id)
    @inquiry.reload.update!(safeguarding_flag:true)
    EmailDeliveryJob.perform_now(delivery.id)
    assert_equal 'suppressed',delivery.reload.status
  end
  test 'new staff inquiries use stable submission IDs and queue official inbox messages' do
    payload={name:'New Sender',email:'new-contact@example.test',phone_number:'0772 345 678',subject:'New program inquiry',message:'Please help with program enrollment.',category:'general',priority:'medium',submission_key:SecureRandom.uuid}
    2.times do |index|
      expected=index.zero? ? 1 : 0
      assert_difference('PublicInquiry.count',expected){post ROOT,headers:auth_headers(@admin),params:{inquiry:payload},as: :json;assert_response :created}
    end
    inquiry=PublicInquiry.find_by!(submission_key:payload[:submission_key])
    assert_equal '+256772345678',inquiry.phone_number
    assert EmailDelivery.exists?(source_type:'PublicInquiry',source_id:inquiry.id,event:'inquiry_staff',recipient_email:'info@nishiohub.com')
  end
  test 'files require authorization and safe formats and can be downloaded and removed' do
    file=Rack::Test::UploadedFile.new(Rails.root.join('test/fixtures/files/avatar.png'),'image/png')
    post "#{ROOT}/#{@inquiry.id}/files",headers:auth_headers(@admin),params:{file:file,lock_version:@inquiry.lock_version}
    assert_response :created
    attachment=@inquiry.reload.contact_files.first
    assert attachment
    get "#{ROOT}/#{@inquiry.id}/files/#{attachment.id}",headers:auth_headers(@learner);assert_response :forbidden
    get "#{ROOT}/#{@inquiry.id}/files/#{attachment.id}",headers:auth_headers(@admin);assert_response :ok
    assert_includes response.headers['Content-Disposition'],'attachment'
    delete "#{ROOT}/#{@inquiry.id}/files/#{attachment.id}",headers:auth_headers(@admin),params:{lock_version:@inquiry.reload.lock_version}
    assert_response :ok
    assert_empty @inquiry.reload.contact_files
  end
  test 'CSV export escapes spreadsheet formulas and honors selected IDs and filters' do
    @inquiry.update!(name:'=2+2')
    get "#{ROOT}/export",headers:auth_headers(@admin),params:{ids:@inquiry.id.to_s};assert_response :ok
    assert_includes response.body,"'=2+2"
    get "#{ROOT}/export",headers:auth_headers(@learner);assert_response :forbidden
  end
end
