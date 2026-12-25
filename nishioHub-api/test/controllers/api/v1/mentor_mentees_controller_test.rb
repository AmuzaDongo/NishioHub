require 'test_helper'

class Api::V1::MentorMenteesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @mentor = create_mentor(email: 'mentor-my-mentees@example.com')
    @other = create_mentor(email: 'other-my-mentees@example.com')
    @mentee = create_mentee(email: 'learner-my-mentees@example.com', full_name: 'Joyce Learner')
    @assigned = create_mentee(email: 'assigned-my-mentees@example.com', full_name: 'Aisha Learner')
    @unrelated = create_mentee(email: 'private-my-mentees@example.com', full_name: 'Private Learner')
    @assigned.create_mentee_profile!(assigned_mentor: @mentor, school: 'My School', grade: 'P6', bio: 'Private biography')
    @service = create_service(mentor: @mentor, title: 'Shared session')
    @booking = create_booking(service: @service, mentee: @mentee, mentor: @mentor, status: 'completed', scheduled_at: 1.day.ago)
    create_booking(service: @service, mentee: @mentee, mentor: @mentor, status: 'confirmed')
    @private_booking = create_booking(service: create_service(mentor: @other, title: 'Private other mentor session'), mentee: @mentee, mentor: @other, status: 'completed')
    create_booking(service: create_service(mentor: @other), mentee: @unrelated, mentor: @other)
  end

  test 'authentication and mentor role are required on every route' do
    ['/api/v1/me/mentees', "/api/v1/me/mentees/#{@mentee.id}", "/api/v1/me/mentees/#{@mentee.id}/records/sessions"].each do |path|
      get path
      assert_response :unauthorized
      get path, headers: auth_headers(@mentee)
      assert_response :forbidden
    end
  end

  test 'list contains assigned and booked mentees and only this mentors session progress' do
    get '/api/v1/me/mentees', headers: auth_headers(@mentor)
    assert_response :ok
    body = response.parsed_body
    assert_equal [@assigned.id, @mentee.id], body['mentees'].map { |row| row['id'] }
    assert_equal 2, body.dig('stats', 'total')
    assert_equal 1, body.dig('stats', 'completed_sessions')
    assert_equal 1, body.dig('stats', 'upcoming_sessions')
    row = body['mentees'].find { |person| person['id'] == @mentee.id }
    assert_equal 50, row['progress']
    assert_equal 2, row['total_sessions']
    assert_equal false, row['assigned']
    refute_includes response.body, @mentee.email
    refute_includes response.body, 'Private biography'
    refute_includes response.body, 'Private Learner'
    assert_equal 'no-store', response.headers['Cache-Control']
  end

  test 'search filters sorting and pagination work on the scoped population' do
    get '/api/v1/me/mentees', headers: auth_headers(@mentor), params: { q: 'My School', connection: 'assigned', sort: 'progress', direction: 'desc', per_page: 5, page: 100 }
    assert_response :ok
    assert_equal [@assigned.id], response.parsed_body['mentees'].map { |row| row['id'] }
    assert_equal 1, response.parsed_body.dig('meta', 'page')
    get '/api/v1/me/mentees', headers: auth_headers(@mentor), params: { sort: 'sessions', direction: 'desc' }
    assert_response :ok
    assert_equal @mentee.id, response.parsed_body['mentees'].first['id']
    get '/api/v1/me/mentees', headers: auth_headers(@mentor), params: { q: '%' }
    assert_response :ok
    assert_empty response.parsed_body['mentees']
    get '/api/v1/me/mentees', headers: auth_headers(@mentor), params: { per_page: 999 }
    assert_response :unprocessable_entity
  end

  test 'unrelated or cancellation-only mentees cannot be opened even by guessing ids' do
    cancelled = create_mentee(email: 'cancelled-my-mentees@example.com')
    create_booking(service: @service, mentee: cancelled, mentor: @mentor, status: 'cancelled')
    [@unrelated, cancelled].each do |person|
      get "/api/v1/me/mentees/#{person.id}", headers: auth_headers(@mentor)
      assert_response :not_found
      get "/api/v1/me/mentees/#{person.id}/records/sessions", headers: auth_headers(@mentor)
      assert_response :not_found
    end
    get "/api/v1/me/mentees/#{@assigned.id}", headers: auth_headers(@mentor)
    assert_response :ok
    @assigned.mentee_profile.update!(assigned_mentor: @other)
    get "/api/v1/me/mentees/#{@assigned.id}", headers: auth_headers(@mentor)
    assert_response :not_found
  end

  test 'detail exposes shared programs and program goals without personal goals or other mentors records' do
    shared = PlatformProgram.create!(title: 'Shared Program', status: 'active')
    private_program = PlatformProgram.create!(title: 'Private Program', status: 'active')
    shared.program_mentor_assignments.create!(user: @mentor)
    shared.program_memberships.create!(user: @mentee, progress: 65)
    private_program.program_mentor_assignments.create!(user: @other)
    private_program.program_memberships.create!(user: @mentee, progress: 20)
    shared.program_goals.create!(title: 'Shared Program Goal', progress: 40)
    private_program.program_goals.create!(title: 'Private Program Goal')
    @mentee.mentee_goals.create!(title: 'Private Personal Goal')
    Review.create!(booking: @booking, service: @service, mentor: @mentor, mentee: @mentee, rating: 5, comment: 'My mentor feedback')
    Review.create!(booking: @private_booking, service: @private_booking.service, mentor: @other, mentee: @mentee, rating: 2, comment: 'Private review of other mentor')
    get "/api/v1/me/mentees/#{@mentee.id}", headers: auth_headers(@mentor)
    assert_response :ok
    body = response.parsed_body
    assert_equal [shared.id], body['programs'].map { |row| row['id'] }
    assert_equal 65, body['programs'].first['progress']
    assert_equal ['Shared Program Goal'], body['goals'].map { |row| row['title'] }
    get '/api/v1/me/mentees', headers: auth_headers(@mentor), params: { program_id: private_program.id }
    assert_response :ok
    assert_empty response.parsed_body['mentees']
    get '/api/v1/me/mentees', headers: auth_headers(@mentor), params: { program_id: shared.id }
    assert_response :ok
    assert_equal [@mentee.id], response.parsed_body['mentees'].map { |row| row['id'] }
    assert_equal 1.0, body.dig('stats', 'hours_mentored')
    assert_equal 5.0, body.dig('stats', 'rating')
    %w[email phone_number bio date_of_birth].each { |key| refute body['mentee'].key?(key) }
    refute_includes response.body, 'Private'
    get "/api/v1/me/mentees/#{@mentee.id}/records/reviews", headers: auth_headers(@mentor)
    assert_response :ok
    assert_equal ['My mentor feedback'], response.parsed_body['items'].map { |row| row['comment'] }
    get "/api/v1/me/mentees/#{@mentee.id}/records/sessions", headers: auth_headers(@mentor), params: { status: 'completed' }
    assert_response :ok
    assert_equal [@booking.id], response.parsed_body['items'].map { |row| row['id'] }
    get "/api/v1/me/mentees/#{@mentee.id}/records/activity", headers: auth_headers(@mentor), params: { q: 'Private' }
    assert_response :ok
    assert_empty response.parsed_body['items']
  end

  test 'session records paginate consistently and reject unknown record kinds' do
    11.times { |index| create_booking(service: @service, mentee: @mentee, mentor: @mentor, scheduled_at: (index + 3).days.from_now) }
    get "/api/v1/me/mentees/#{@mentee.id}/records/sessions", headers: auth_headers(@mentor)
    assert_response :ok
    body = response.parsed_body
    assert_equal 13, body.dig('meta', 'total')
    assert_equal 10, body['items'].size
    first_page_ids = body['items'].map { |row| row['id'] }
    get "/api/v1/me/mentees/#{@mentee.id}/records/sessions", headers: auth_headers(@mentor), params: { page: 2 }
    assert_response :ok
    assert_equal 3, response.parsed_body['items'].size
    assert_empty first_page_ids & response.parsed_body['items'].map { |row| row['id'] }
    get "/api/v1/me/mentees/#{@mentee.id}/records/private", headers: auth_headers(@mentor)
    assert_response :unprocessable_entity
  end

  test 'group participants are connected without exposing another mentors group members' do
    learner = create_mentee(email: 'group-my-mentees@example.com')
    private_learner = create_mentee(email: 'private-group-my-mentees@example.com')
    @booking.booking_participants.create!(user: learner, attended: true)
    @private_booking.booking_participants.create!(user: private_learner)
    get '/api/v1/me/mentees', headers: auth_headers(@mentor), params: { connection: 'booked' }
    assert_response :ok
    rows = response.parsed_body['mentees']
    assert_includes rows.map { |row| row['id'] }, learner.id
    refute_includes rows.map { |row| row['id'] }, private_learner.id
    assert_equal 100, rows.find { |row| row['id'] == learner.id }['progress']
    get "/api/v1/me/mentees/#{learner.id}/records/sessions", headers: auth_headers(@mentor)
    assert_response :ok
    assert_equal [@booking.id], response.parsed_body['items'].map { |row| row['id'] }
    get '/api/v1/me/mentorship', headers: auth_headers(@mentor)
    assert_response :ok
    assert_includes response.parsed_body['mentees'].map { |row| row['id'] }, learner.id
    @booking.booking_participants.find_by!(user: learner).destroy!
    get "/api/v1/me/mentees/#{learner.id}", headers: auth_headers(@mentor)
    assert_response :not_found
  end

  test 'message capability respects blocks and contact preferences' do
    @mentee.create_account_setting!(allow_contact_requests: false)
    get "/api/v1/me/mentees/#{@mentee.id}", headers: auth_headers(@mentor)
    assert_response :ok
    assert_equal false, response.parsed_body.dig('capabilities', 'message')
    @mentee.account_setting.update!(allow_contact_requests: true)
    MessagingBlock.create!(blocker: @mentee, blocked: @mentor)
    get "/api/v1/me/mentees/#{@mentee.id}", headers: auth_headers(@mentor)
    assert_response :ok
    assert_equal false, response.parsed_body.dig('capabilities', 'message')
  end
end
