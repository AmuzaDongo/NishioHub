class AdminMentorQuery
  STATUS = "CASE WHEN users.is_active IS TRUE THEN 'active' WHEN mentor_profiles.management_status = 'suspended' THEN 'suspended' ELSE 'inactive' END".freeze
  MENTEES = '(SELECT COUNT(*) FROM mentee_profiles WHERE mentee_profiles.assigned_mentor_id = users.id)'.freeze
  SESSIONS = "(SELECT COUNT(*) FROM bookings WHERE bookings.mentor_id = users.id AND bookings.status = 'completed')".freeze
  RATING = '(SELECT AVG(rating) FROM reviews WHERE reviews.mentor_id = users.id)'.freeze
  attr_reader :params
  def initialize(params)
    @params = params
  end
  def base = User.with_role('mentor')
  def page
    value = params.fetch(:page, '1').to_s
    reject!('Choose a valid page') unless value.match?(/\A[1-9]\d{0,4}\z/)
    value.to_i
  end
  def per_page
    value = params.fetch(:per_page, '5').to_s
    reject!('Choose 5, 10, 25 or 50 mentors per page') unless %w[5 10 25 50].include?(value)
    value.to_i
  end
  def filtered
    scope = base.left_joins(:mentor_profile)
    if params[:q].present?
      term = "%#{ActiveRecord::Base.sanitize_sql_like(params[:q].to_s.strip.first(150))}%"
      scope = scope.where(<<~SQL.squish, term: term)
        users.full_name ILIKE :term OR users.email ILIKE :term OR mentor_profiles.title ILIKE :term
        OR mentor_profiles.industry ILIKE :term
        OR EXISTS (SELECT 1 FROM mentor_skills ms JOIN skills s ON s.id = ms.skill_id WHERE ms.mentor_profile_id = mentor_profiles.id AND s.name ILIKE :term)
      SQL
    end
    tab = params[:tab].presence || 'all'
    reject!('Choose a valid mentor tab') unless %w[all pending active inactive suspended].include?(tab)
    scope = scope.where("#{STATUS} = ?", tab) if %w[active inactive suspended].include?(tab)
    scope = scope.where('mentor_profiles.is_verified IS NOT TRUE').where.not(id: MentorApplication.where(status: 'rejected').select(:user_id)) if tab == 'pending'
    status = params[:status].presence || 'all'
    reject!('Choose a valid account status') unless %w[all active inactive suspended].include?(status)
    scope = scope.where("#{STATUS} = ?", status) unless status == 'all'
    verification = params[:verification].presence || 'all'
    reject!('Choose a valid verification state') unless %w[all verified unverified missing].include?(verification)
    scope = scope.where(mentor_profiles: { is_verified: verification == 'verified' }) if %w[verified unverified].include?(verification)
    scope = scope.where(mentor_profiles: { id: nil }) if verification == 'missing'
    visibility = params[:visibility].presence || 'all'
    reject!('Choose a valid publication state') unless %w[all published unpublished].include?(visibility)
    scope = scope.where(mentor_profiles: { is_published: visibility == 'published' }) unless visibility == 'all'
    scope = scope.where(mentor_profiles: { id: MentorSkill.where(skill_id: id!(params[:skill_id])).select(:mentor_profile_id) }) if params[:skill_id].present?
    scope = scope.where(id: ProgramMentorAssignment.active.where(platform_program_id: id!(params[:program_id])).select(:user_id)) if params[:program_id].present?
    scope
  end
  def ordered(scope = filtered)
    columns = { 'name' => 'users.full_name', 'joined' => 'users.created_at', 'experience' => 'mentor_profiles.years_of_experience', 'mentees' => MENTEES, 'sessions' => SESSIONS, 'rating' => RATING }
    key = params[:sort].presence || 'name'
    direction = params[:direction].presence || 'asc'
    reject!('Choose valid mentor sorting') unless columns.key?(key) && %w[asc desc].include?(direction)
    scope.order(Arel.sql("#{columns.fetch(key)} #{direction.upcase} NULLS LAST, users.id ASC"))
  end
  def report
    months = (params[:months].presence || '6').to_s
    reject!('Choose 3, 6 or 12 months') unless %w[3 6 12].include?(months)
    zone = ActiveSupport::TimeZone[SystemSetting.config['timezone']]
    now = Time.current.in_time_zone(zone)
    month = now.beginning_of_month
    total = base.count
    verified = base.joins(:mentor_profile).where(mentor_profiles: { is_verified: true }).count
    unverified = base.left_joins(:mentor_profile).where('mentor_profiles.is_verified IS NOT TRUE')
    rejected = unverified.where(id: MentorApplication.where(status: 'rejected').select(:user_id)).count
    pending = total - verified - rejected
    sessions = Booking.where(mentor_id: base.select(:id), status: 'confirmed').where("scheduled_at + duration * INTERVAL '1 minute' > ?", now).count
    active_mentees = User.with_role('mentee').where(is_active: true, id: MenteeProfile.where(assigned_mentor_id: base.where(is_active: true).select(:id)).where.not(management_status: %w[graduated suspended inactive]).select(:user_id)).count
    ratings = Review.where(mentor_id: base.select(:id))
    trend = (months.to_i - 1).downto(0).map do |offset|
      start = month - offset.months
      { month: start.to_date.iso8601, count: base.where('users.created_at < ?', [start + 1.month, now].min).count }
    end
    primary_skill = "COALESCE((SELECT skills.name FROM mentor_skills JOIN skills ON skills.id = mentor_skills.skill_id JOIN mentor_profiles mp ON mp.id = mentor_skills.mentor_profile_id WHERE mp.user_id = users.id ORDER BY skills.id LIMIT 1), 'Unspecified')"
    distribution = base.group(Arel.sql(primary_skill)).count.sort_by { |name, count| [-count, name] }
    distribution = distribution.first(4) + [['Others', distribution.drop(4).sum(&:last)]] if distribution.size > 5
    previous = base.where('users.created_at < ?', month).count
    { stats: { total: total, active: base.where(is_active: true).count, verified: verified,
        published: base.joins(:mentor_profile).where(mentor_profiles: { is_published: true }).count,
        missing: base.left_joins(:mentor_profile).where(mentor_profiles: { id: nil }).count,
        pending: pending, active_sessions: sessions, active_mentees: active_mentees,
        rating: ratings.average(:rating)&.to_f&.round(1), review_count: ratings.count,
        total_change: AdminReportingPeriod.change(total, previous) },
      trend: trend, months: months.to_i, growth_change: AdminReportingPeriod.change(total, trend.first[:count]), growth_count: total - trend.first[:count],
      expertise: distribution.map { |name, count| { name: name, count: count } },
      verification: [{ key: 'verified', name: 'Verified', count: verified }, { key: 'pending', name: 'Pending', count: pending }, { key: 'rejected', name: 'Rejected', count: rejected }] }
  end
  private
  def reject!(message) = raise Administration::Rejected.new(message, :unprocessable_entity)
  def id!(value) = AdminMenteeQuery.positive_id!(value)
end
