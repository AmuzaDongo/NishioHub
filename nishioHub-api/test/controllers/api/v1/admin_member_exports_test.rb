require 'test_helper'
require 'csv'
class Api::V1::AdminMemberExportsTest < ActionDispatch::IntegrationTest
  setup do
    SystemSetting.current.update!(values: SystemSetting::DEFAULTS)
    @admin = create_user(role: create_role('admin'), email: 'export-admin@example.test')
    @mentor = create_mentor(full_name: 'Élodie O’Connor')
    @mentee = create_mentee(full_name: 'Aisha Learner')
    @mentee.create_mentee_profile!(assigned_mentor: @mentor, school: 'Nishio School')
    @program = PlatformProgram.create!(title: 'Technology Mentorship', status: 'active')
    @program.program_mentor_assignments.create!(user: @mentor)
    @program.program_memberships.create!(user: @mentee)
    @headers = auth_headers(@admin)
  end
  test 'mentor CSV and PDF use filtered selected records with live program information and embedded branding' do
    get '/api/v1/admin/mentors/export', headers: @headers, params: { format: 'csv', mentor_ids: [@mentor.id], program_id: @program.id }
    assert_response :ok
    csv = CSV.parse(response.body, headers: true)
    assert_equal [@mentor.id.to_s], csv.map { |row| row['id'] }
    assert_equal @program.title, csv.first['programs']
    assert_equal '1', csv.first['mentees']
    assert_equal @mentor.full_name, csv.first['name']
    get '/api/v1/admin/mentors/export', headers: @headers, params: { format: 'pdf', mentor_ids: [@mentor.id] }
    assert_response :ok
    assert_equal 'application/pdf', response.media_type
    assert_includes response.headers['Content-Disposition'], '.pdf'
    assert response.body.start_with?('%PDF-')
    assert_includes response.body, '/Subtype /Image'
    assert_includes response.body, '/FontFile2'
    assert_equal 1, AdministrationAudit.where(action: 'mentors.exported').order(:id).last.changeset['count']
  end
  test 'mentee export supports both formats respects filters and never exports passwords' do
    get '/api/v1/admin/mentees/export', headers: @headers, params: { format: 'csv', user_ids: [@mentee.id], program_id: @program.id }
    assert_response :ok
    csv = CSV.parse(response.body, headers: true)
    assert_equal @mentor.full_name, csv.first['mentor']
    assert_equal @program.title, csv.first['program']
    assert_not_includes csv.headers, 'password'
    get '/api/v1/admin/mentees/export', headers: @headers, params: { format: 'pdf', user_ids: [@mentee.id] }
    assert_response :ok
    assert_equal 'application/pdf', response.media_type
    assert response.body.start_with?('%PDF-')
    assert_includes response.body, '/Subtype /Image'
    get '/api/v1/admin/mentees/export', headers: @headers, params: { format: 'csv', q: 'No Matches' }
    assert_empty CSV.parse(response.body, headers: true)
    get '/api/v1/admin/mentees/export', headers: @headers, params: { format: 'pdf', q: 'No Matches' }
    assert_response :ok
  end
  test 'reports paginate and embed the configured logo and unicode fonts' do
    png = ChunkyPNG::Image.new(3, 2, ChunkyPNG::Color.rgb(90, 20, 200)).to_blob
    SystemSetting.current.logo.attach(io: StringIO.new(png), filename: 'platform-logo.png', content_type: 'image/png')
    row = { id: 1, name: 'Élodie O’Connor', email: 'long.' * 15 + 'name@example.test', phone: '+256772345678', expertise: 'Technology; Leadership', programs: @program.title, mentees: 1, completed_sessions: 3, rating: 4.8, status: 'active', verified: true, joined: Time.current.iso8601 }
    pdf = AdminMemberReportPdf.new(kind: 'mentor', rows: 40.times.map { |i| row.merge(id: i + 1) }, actor: @admin, filters: ['All records'], selected: false).render
    assert_operator pdf.scan(%r{/Type /Page\b}).size, :>, 1
    assert_includes pdf, '/Width 3'
    assert_includes pdf, '/Height 2'
    assert_includes pdf, '/FontFile2'
  end
  test 'export permissions invalid formats and print limits are enforced' do
    [['pdf', 2_001], ['csv', 10_001]].each do |format, count|
      error = assert_raises(Administration::Rejected) { AdminMemberExport.new(kind: 'mentor', scope: Struct.new(:count).new(count), params: { format: format }, actor: @admin) }
      assert_includes error.message, 'Narrow the filters'
    end
    get '/api/v1/admin/mentors/export', headers: auth_headers(@mentee), params: { format: 'pdf' }
    assert_response :forbidden
    get '/api/v1/admin/mentees/export', headers: @headers, params: { format: 'html' }
    assert_response :unprocessable_entity
    @admin.role.update!(permissions: ['users.read'])
    get '/api/v1/admin/mentees/export', headers: @headers, params: { format: 'pdf' }
    assert_response :forbidden
  end
end
