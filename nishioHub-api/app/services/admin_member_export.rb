require 'csv'
class AdminMemberExport
  CSV_LIMIT = 10_000
  PDF_LIMIT = 2_000
  attr_reader :format, :count
  def initialize(kind:, scope:, params:, actor:)
    @kind, @scope, @params, @actor = kind, scope, params, actor
    @format = params[:format].presence || 'csv'
    raise Administration::Rejected.new('Choose CSV or PDF for the export.', :unprocessable_entity) unless %w[csv pdf].include?(@format)
    @count = scope.count
    limit = @format == 'pdf' ? PDF_LIMIT : CSV_LIMIT
    if count > limit
      raise Administration::Rejected.new("Choose #{limit.to_fs(:delimited)} or fewer #{@kind}s for #{@format.upcase} export. Narrow the filters or select specific records.", :unprocessable_entity)
    end
  end
  def content
    list = rows
    if format == 'pdf'
      AdminMemberReportPdf.new(kind: @kind, rows: list, actor: @actor, filters: filter_summary, selected: selected?).render
    else
      headers = @kind == 'mentor' ? %w[id name email phone expertise status verified joined programs mentees completed_sessions rating] : %w[id full_name email phone_number school grade program mentor progress completed_sessions status joined_at email_verified]
      CSV.generate { |csv| csv << headers; list.each { |row| csv << headers.map { |key| AdminUserQuery.csv_cell(row[key.to_sym]) } } }
    end
  end
  def filename = "nishiohub-#{@kind}s.#{format}"
  def content_type = format == 'pdf' ? 'application/pdf' : 'text/csv; charset=utf-8'
  private
  def selected? = @params[:mentor_ids].present? || @params[:user_ids].present?
  def filter_summary
    result = []
    result << "Search: #{@params[:q].to_s.strip.first(150)}" if @params[:q].present?
    { tab: 'View', status: 'Status', verification: 'Verification', visibility: 'Visibility' }.each do |key, label|
      result << "#{label}: #{@params[key].to_s.humanize}" if @params[key].present? && @params[key] != 'all'
    end
    { skill_id: [Skill, :name, 'Expertise'], program_id: [PlatformProgram, :title, 'Program'], mentor_id: [User, :full_name, 'Mentor'] }.each do |key, (model, field, label)|
      result << "#{label}: #{model.find_by(id: @params[key])&.public_send(field) || @params[key]}" if @params[key].present?
    end
    result.presence || ['All records']
  end
  def rows
    list = []
    (count / 100.0).ceil.times do |page|
      batch = @scope.limit(100).offset(page * 100)
      list.concat(@kind == 'mentor' ? mentor_rows(batch) : mentee_rows(batch))
    end
    list
  end
  def mentee_rows(scope)
    AdminMenteeQuery.rows(scope, @actor).map do |row|
      { id: row[:id], full_name: row[:full_name], email: row[:email], phone_number: row[:phone_number],
        school: row[:school], grade: row[:grade], program: row.dig(:program, :title), mentor: row.dig(:mentor, :name),
        progress: row[:progress], completed_sessions: row[:completed_sessions], status: row[:status], joined_at: row[:created_at], email_verified: row[:is_verified] }
    end
  end
  def mentor_rows(scope)
    people = scope.includes(:role, :additional_roles, mentor_profile: :skills).to_a
    ids = people.map(&:id)
    programs = ProgramMentorAssignment.active.where(user_id: ids).includes(:platform_program).group_by(&:user_id)
    mentees = MenteeProfile.where(assigned_mentor_id: ids).group(:assigned_mentor_id).count
    sessions = Booking.where(mentor_id: ids, status: 'completed').group(:mentor_id).count
    ratings = Review.where(mentor_id: ids).group(:mentor_id).average(:rating)
    people.map do |user|
      profile = user.mentor_profile
      { id: user.id, name: user.full_name, email: user.email, phone: user.phone_number,
        expertise: profile&.skills&.map(&:name)&.join('; '), status: user.is_active? ? 'active' : profile&.management_status == 'suspended' ? 'suspended' : 'inactive',
        verified: !!profile&.is_verified, joined: user.created_at&.iso8601,
        programs: programs.fetch(user.id, []).map { |assignment| assignment.platform_program.title }.join('; '),
        mentees: mentees.fetch(user.id, 0), completed_sessions: sessions.fetch(user.id, 0), rating: ratings[user.id]&.to_f&.round(1) }
    end
  end
end
