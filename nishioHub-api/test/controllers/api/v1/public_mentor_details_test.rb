require 'test_helper'
class Api::V1::PublicMentorDetailsTest < ActionDispatch::IntegrationTest
  setup do
    @mentor=create_mentor(email:'profile-details@example.test',full_name:'Public Mentor')
    @learner=create_mentee(email:'profile-learner@example.test')
    @service=create_service(mentor:@mentor,duration:60)
    @mentor.mentor_profile.update!(industry:'Technology',mentorship_formats:%w[online hybrid],education:[{degree:'Computing',institution:'Test University',year:'2021'}],experience:[{title:'Engineer',company:'Example',period:'2021 – Present'}])
    @slot=@mentor.availability_slots.create!(starts_at:5.days.from_now,ends_at:5.days.from_now+1.hour)
  end
  test 'direct public profile includes real metrics and only public related content' do
    program=PlatformProgram.create!(title:'Public Program',description:'A mentorship program',status:'active')
    draft=PlatformProgram.create!(title:'Private Draft',status:'draft')
    [program,draft].each{|item|ProgramMentorAssignment.create!(platform_program:item,user:@mentor,is_active:true)}
    resource=PlatformResource.create!(title:'Public Guide',description:'A learning guide',created_by:@mentor,resource_type:'link',url:'https://example.test/guide',published:true,visibility:'platform')
    PlatformResource.create!(title:'Internal Guide',created_by:@mentor,resource_type:'link',url:'https://example.test/private',published:true,visibility:'program',platform_program:program)
    create_booking(service:@service,mentor:@mentor,mentee:@learner,status:'completed',scheduled_at:2.days.ago)
    create_booking(service:@service,mentor:@mentor,mentee:@learner,status:'completed',scheduled_at:3.days.ago)
    get "/api/v1/mentors/#{@mentor.id}"
    assert_response :ok
    data=response.parsed_body
    assert_equal 1,data['mentees_supported']
    assert_equal [program.id],data['programs'].map{|item|item['id']}
    assert_equal [resource.id],data['resources'].map{|item|item['id']}
    assert_equal 'Technology',data['industry']
    assert_equal %w[online hybrid],data['mentorship_formats']
    assert_equal 'Computing',data['education'][0]['degree']
    assert_equal [@service.id],data['services'].map{|item|item['id']}
    assert_equal [@slot.id],data['availability'].map{|item|item['id']}
    @mentor.mentor_profile.update!(is_published:false)
    get "/api/v1/mentors/#{@mentor.id}"
    assert_response :not_found
  end
  test 'booking accepts a fitting published slot and prevents reusing it' do
    post '/api/v1/bookings',headers:auth_headers(@learner),params:{service_id:@service.id,availability_slot_id:@slot.id,scheduled_at:@slot.starts_at.iso8601},as: :json
    assert_response :created
    assert @slot.reload.is_booked
    assert_equal @slot.starts_at,Booking.find(response.parsed_body['id']).scheduled_at
    assert_no_difference('Booking.count') do
      post '/api/v1/bookings',headers:auth_headers(@learner),params:{service_id:@service.id,availability_slot_id:@slot.id,scheduled_at:@slot.starts_at.iso8601},as: :json
      assert_response :not_found
    end
  end
  test 'booking rejects slots shorter than selected session and unpublished mentors' do
    @slot.update!(ends_at:@slot.starts_at+30.minutes)
    assert_no_difference('Booking.count') do
      post '/api/v1/bookings',headers:auth_headers(@learner),params:{service_id:@service.id,availability_slot_id:@slot.id,scheduled_at:@slot.starts_at.iso8601},as: :json
      assert_response :unprocessable_entity
    end
    assert_not @slot.reload.is_booked
    @mentor.mentor_profile.update!(is_published:false)
    post '/api/v1/bookings',headers:auth_headers(@learner),params:{service_id:@service.id,scheduled_at:7.days.from_now.iso8601},as: :json
    assert_response :unprocessable_entity
  end
end
