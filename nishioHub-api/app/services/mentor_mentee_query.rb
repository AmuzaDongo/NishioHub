# Mentor-facing reporting deliberately avoids admin serializers and private learner records.
class MentorMenteeQuery
  def initialize(mentor)
    @mentor = mentor
  end

  def base
    assigned = MenteeProfile.where(assigned_mentor_id: @mentor.id).select(:user_id)
    own = @mentor.mentor_bookings.where.not(status: 'cancelled')
    booked = own.select(:mentee_id)
    participants = BookingParticipant.where(booking_id: own.select(:id)).select(:user_id)
    people = User.with_role('mentee')
    people.where(id: assigned).or(people.where(id: booked)).or(people.where(id: participants)).left_joins(:mentee_profile)
  end

  def find!(id) = base.find(id)
  def summary_rows = rows(with_counts(base.order(:full_name)))

  def index(params)
    scope = base
    text = params[:q].to_s.strip.first(150)
    if text.present?
      term = "%#{ActiveRecord::Base.sanitize_sql_like(text)}%"
      scope = scope.where('users.full_name ILIKE :q OR mentee_profiles.school ILIKE :q OR mentee_profiles.grade ILIKE :q', q: term)
    end
    state = params[:status].to_s
    scope = scope.where(status_sql + ' = ?', state) if %w[active inactive graduated suspended].include?(state)
    if params[:connection] == 'assigned'
      scope = scope.where(mentee_profiles: { assigned_mentor_id: @mentor.id })
    elsif params[:connection] == 'booked'
      own = @mentor.mentor_bookings.where.not(status: 'cancelled')
      scope = scope.where(id: own.select(:mentee_id)).or(scope.where(id: BookingParticipant.where(booking_id: own.select(:id)).select(:user_id)))
    end
    if params[:program_id].present?
      # Program filters can only reference programs this mentor is assigned to.
      scope = scope.where(id: shared_memberships.where(platform_program_id: params[:program_id]).select(:user_id))
    end
    size = params.fetch(:per_page, 10).to_i
    raise Administration::Rejected.new('Choose 5, 10, 25 or 50 rows per page', :unprocessable_entity) unless [5, 10, 25, 50].include?(size)
    total = scope.count
    pages = (total.to_f / size).ceil
    page = [[params.fetch(:page, 1).to_i, 1].max, [pages, 1].max].min
    direction = params[:direction] == 'desc' ? 'DESC' : 'ASC'
    column = { 'name' => 'users.full_name', 'school' => 'mentee_profiles.school', 'sessions' => 'mentor_completed', 'progress' => 'mentor_progress' }.fetch(params[:sort].to_s, 'users.full_name')
    people = with_counts(scope).order(Arel.sql("#{column} #{direction} NULLS LAST, users.id ASC")).limit(size).offset((page - 1) * size)
    counts = base.group(Arel.sql(status_sql)).count
    own_bookings = @mentor.mentor_bookings.where.not(status: 'cancelled')
    bookings = own_bookings.where(mentee_id: base.select('users.id')).or(own_bookings.where(id: BookingParticipant.where(user_id: base.select('users.id')).select(:booking_id)))
    { mentees: rows(people), meta: { page: page, per_page: size, total: total, total_pages: pages },
      stats: { total: counts.values.sum, active: counts.fetch('active', 0), completed_sessions: bookings.where(status: 'completed').count,
        upcoming_sessions: bookings.where(status: 'confirmed', scheduled_at: Time.current..).count },
      statuses: %w[active inactive graduated suspended].index_with { |key| counts.fetch(key, 0) },
      programs: PlatformProgram.active.where(id: shared_memberships.where(user_id: base.select('users.id')).select(:platform_program_id)).order(:title).map { |program| { id: program.id, title: program.title } } }
  end

  def detail(user)
    sessions = bookings_for(user)
    ratings = reviews_for(user)
    { mentee: rows(with_counts(base.where(users: { id: user.id }))).first,
      stats: { total_sessions: sessions.count, completed_sessions: sessions.where(status: 'completed').count,
        upcoming_sessions: sessions.where(status: 'confirmed', scheduled_at: Time.current..).count,
        hours_mentored: (sessions.where(status: 'completed').sum(:duration) / 60.0).round(1),
        rating: ratings.average(:rating)&.to_f&.round(1), review_count: ratings.count },
      sessions: session_rows(sessions.order(scheduled_at: :desc, id: :desc).limit(3)),
      programs: program_rows(user), goals: goal_rows(user),
      capabilities: { message: message_allowed?(user) }, timezone: SystemSetting.config['timezone'] }
  end

  def records(user, kind, params)
    scope = case kind
    when 'sessions', 'activity' then bookings_for(user).joins(:service)
    when 'reviews' then reviews_for(user)
    else raise Administration::Rejected.new('Choose sessions, reviews or activity', :unprocessable_entity)
    end
    if params[:q].present?
      term = "%#{ActiveRecord::Base.sanitize_sql_like(params[:q].to_s.strip.first(150))}%"
      scope = kind == 'reviews' ? scope.where('reviews.comment ILIKE ?', term) : scope.where('services.title ILIKE ? OR bookings.session_title ILIKE ?', term, term)
    end
    scope = scope.where(status: params[:status]) if kind == 'sessions' && Booking::STATUSES.include?(params[:status])
    total = scope.count
    pages = (total / 10.0).ceil
    page = [[params.fetch(:page, 1).to_i, 1].max, [pages, 1].max].min
    items = scope.order(kind == 'activity' ? { updated_at: :desc, id: :desc } : kind == 'reviews' ? { created_at: :desc, id: :desc } : { scheduled_at: :desc, id: :desc }).limit(10).offset((page - 1) * 10)
    rows = if kind == 'reviews'
      items.includes(:service).map { |review| { id: review.id, rating: review.rating, comment: review.comment, title: review.service.title, created_at: review.created_at.iso8601 } }
    else
      session_rows(items)
    end
    { items: rows, meta: { page: page, per_page: 10, total: total, total_pages: pages } }
  end

  private

  def status_sql
    "CASE WHEN users.is_active IS NOT TRUE THEN CASE WHEN mentee_profiles.management_status = 'suspended' THEN 'suspended' ELSE 'inactive' END WHEN mentee_profiles.management_status = 'graduated' THEN 'graduated' ELSE 'active' END"
  end

  def with_counts(scope)
    # The mentor id comes from authentication, never request parameters.
    own = "FROM bookings b WHERE b.mentor_id = #{@mentor.id.to_i} AND (b.mentee_id = users.id OR EXISTS (SELECT 1 FROM booking_participants bp WHERE bp.booking_id = b.id AND bp.user_id = users.id)) AND b.status <> 'cancelled'"
    total = "(SELECT COUNT(*) #{own})"
    completed = "(SELECT COUNT(*) #{own} AND b.status = 'completed')"
    scope.select('users.*', "#{completed} AS mentor_completed", "#{total} AS mentor_total", "CASE WHEN #{total} = 0 THEN 0 ELSE ROUND(100.0 * #{completed} / #{total}) END AS mentor_progress", "#{status_sql} AS mentor_state")
  end

  def rows(scope)
    users = scope.includes(:profile, :mentee_profile, avatar_attachment: :blob).to_a
    memberships = shared_memberships.where(user_id: users.map(&:id)).includes(:platform_program).group_by(&:user_id)
    users.map do |user|
      profile = user.mentee_profile
      { id: user.id, name: user.full_name, avatar: user.avatar_url, school: profile&.school, grade: profile&.grade,
        status: user[:mentor_state], assigned: profile&.assigned_mentor_id == @mentor.id,
        completed_sessions: user[:mentor_completed].to_i, total_sessions: user[:mentor_total].to_i, progress: user[:mentor_progress].to_i,
        programs: memberships.fetch(user.id, []).map { |membership| { id: membership.platform_program_id, title: membership.platform_program.title, progress: membership.progress } } }
    end
  end

  def shared_memberships
    ProgramMembership.active.where(platform_program_id: ProgramMentorAssignment.active.where(user_id: @mentor.id).select(:platform_program_id))
      .where(platform_program_id: PlatformProgram.active.select(:id))
  end

  def program_rows(user)
    shared_memberships.where(user_id: user.id).includes(:platform_program).order(:id).map do |membership|
      program = membership.platform_program
      { id: program.id, title: program.title, description: program.description, progress: membership.progress,
        completed_at: membership.completed_at&.iso8601, starts_on: program.starts_on&.iso8601, ends_on: program.ends_on&.iso8601 }
    end
  end

  def goal_rows(user)
    ProgramGoal.kept.where(platform_program_id: shared_memberships.where(user_id: user.id).select(:platform_program_id)).includes(:platform_program).order(:id).map do |goal|
      { id: goal.id, title: goal.title, program: goal.platform_program.title, progress: goal.progress, completed: goal.completed, target_date: goal.target_date&.iso8601 }
    end
  end

  def bookings_for(user)
    scope = @mentor.mentor_bookings
    scope.where(mentee_id: user.id).or(scope.where(id: BookingParticipant.where(user_id: user.id).select(:booking_id)))
  end
  def reviews_for(user) = @mentor.mentor_reviews.joins(:booking).where(mentee_id: user.id, bookings: { mentor_id: @mentor.id, mentee_id: user.id, status: 'completed' })
  def session_rows(scope)
    scope.includes(:service).map do |booking|
      { id: booking.id, title: booking.session_title.presence || booking.service.title, status: booking.status,
        scheduled_at: booking.scheduled_at.iso8601, duration: booking.duration, updated_at: booking.updated_at.iso8601 }
    end
  end
  def message_allowed?(user)
    known = ConversationMembership.where(conversation_id: @mentor.conversation_memberships.select(:conversation_id)).exists?(user_id: user.id)
    user.is_active? && (user.account_setting&.allow_contact_requests != false || known) &&
      !MessagingBlock.where(blocker_id: @mentor.id, blocked_id: user.id).or(MessagingBlock.where(blocker_id: user.id, blocked_id: @mentor.id)).exists?
  end
end
