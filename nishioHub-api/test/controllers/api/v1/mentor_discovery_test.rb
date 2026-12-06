require 'test_helper'
class Api::V1::MentorDiscoveryTest < ActionDispatch::IntegrationTest
  setup do
    @mentor=create_mentor(email:'discover@example.test',full_name:'Discovery Mentor',title:'Education Specialist',skills:['Teaching','Leadership'])
    @mentor.mentor_profile.update!(industry:'Education',years_of_experience:8,mentorship_formats:%w[online hybrid])
    @other=create_mentor(email:'discover-other@example.test',skills:['Teaching'],accepting:false)
    @other.mentor_profile.update!(industry:'Technology',years_of_experience:12,mentorship_formats:['in_person'])
    @learner=create_mentee(email:'discover-learner@example.test')
  end
  test 'public search covers title industry and skills and escapes wildcard searches' do
    %w[Education Leadership Specialist].each do |q|
      get '/api/v1/mentors',params:{q:q}
      assert_response :ok
      assert_equal [@mentor.id],response.parsed_body['mentors'].map{|m|m['id']}
    end
    get '/api/v1/mentors',params:{q:'%'}
    assert_response :ok
    assert_empty response.parsed_body['mentors']
  end
  test 'combined discovery filters and facets use distinct published active mentors' do
    hidden=create_mentor(email:'hidden-discovery@example.test',skills:['Hidden Skill'])
    hidden.mentor_profile.update!(is_published:false,industry:'Hidden Industry')
    get '/api/v1/mentors',params:{industry:'Education',experience:'6_10',formats:'hybrid,online',skill:'Teaching'}
    assert_response :ok
    data=response.parsed_body
    assert_equal [@mentor.id],data['mentors'].map{|m|m['id']}
    assert_equal 1,data.dig('meta','total')
    assert_equal 1,data.dig('filters','experience','6_10')
    assert_equal 1,data.dig('filters','formats','hybrid')
    assert_not_includes data.dig('filters','skills'),'Hidden Skill'
    assert_not_includes data.dig('filters','industries'),'Hidden Industry'
    assert_equal %w[online hybrid],data['mentors'][0]['mentorship_formats']
  end
  test 'this week availability requires a future unbooked slot and accepting bookings' do
    @mentor.availability_slots.create!(starts_at:2.days.from_now,ends_at:2.days.from_now+1.hour,is_booked:true)
    @other.availability_slots.create!(starts_at:2.days.from_now,ends_at:2.days.from_now+1.hour)
    get '/api/v1/mentors',params:{availability:'this_week'}
    assert_response :ok
    assert_empty response.parsed_body['mentors']
    @mentor.availability_slots.create!(starts_at:3.days.from_now,ends_at:3.days.from_now+1.hour)
    get '/api/v1/mentors',params:{availability:'this_week'}
    assert_equal [@mentor.id],response.parsed_body['mentors'].map{|m|m['id']}
    assert response.parsed_body['mentors'][0]['available_this_week']
  end
  test 'experience sorting and pagination are stable and reject invalid filters' do
    get '/api/v1/mentors',params:{sort:'experience',per_page:1,page:1}
    assert_equal [@other.id],response.parsed_body['mentors'].map{|m|m['id']}
    get '/api/v1/mentors',params:{sort:'experience',per_page:1,page:2}
    assert_equal [@mentor.id],response.parsed_body['mentors'].map{|m|m['id']}
    [{formats:'invalid'},{experience:'invalid'},{availability:'invalid'},{sort:'invalid'},{page:'oops'},{per_page:1000}].each do |params|
      get '/api/v1/mentors',params:params
      assert_response :unprocessable_entity
    end
  end
  test 'saved mentors are idempotent private and restricted to published profiles' do
    put "/api/v1/me/mentor-bookmarks/#{@mentor.id}"
    assert_response :unauthorized
    2.times do
      put "/api/v1/me/mentor-bookmarks/#{@mentor.id}",headers:auth_headers(@learner)
      assert_response :no_content
    end
    assert_equal 1,@learner.mentor_bookmarks.count
    get '/api/v1/me/mentor-bookmarks',headers:auth_headers(@learner)
    assert_equal [@mentor.id],response.parsed_body['mentor_ids']
    get '/api/v1/me/mentor-bookmarks',headers:auth_headers(@other)
    assert_empty response.parsed_body['mentor_ids']
    @mentor.mentor_profile.update!(is_published:false)
    get '/api/v1/me/mentor-bookmarks',headers:auth_headers(@learner)
    assert_empty response.parsed_body['mentor_ids']
    put "/api/v1/me/mentor-bookmarks/#{@mentor.id}",headers:auth_headers(@learner)
    assert_response :not_found
    delete "/api/v1/me/mentor-bookmarks/#{@mentor.id}",headers:auth_headers(@learner)
    assert_response :no_content
    assert_empty @learner.mentor_bookmarks
  end
  test 'mentors maintain discovery fields through their authenticated profile' do
    patch '/api/v1/me/mentor_profile',headers:auth_headers(@mentor),params:{industry:'Finance',mentorship_formats:['in_person']},as: :json
    assert_response :ok
    assert_equal 'Finance',response.parsed_body['industry']
    assert_equal ['in_person'],response.parsed_body['mentorship_formats']
    patch '/api/v1/me/mentor_profile',headers:auth_headers(@mentor),params:{mentorship_formats:['invalid']},as: :json
    assert_response :unprocessable_entity
    assert_equal ['in_person'],@mentor.mentor_profile.reload.mentorship_formats
  end
end
