class AdminMentorDetails
  def initialize(user)
    @user = user
  end
  def assignments = @assignments ||= ProgramMentorAssignment.active.where(user: @user).includes(:platform_program)
  def mentees = MenteeProfile.where(assigned_mentor_id: @user.id, user_id: User.with_role('mentee').select(:id))
  def completed = @user.mentor_bookings.where(status: 'completed')
  def reviews = @user.mentor_reviews
  def summary
    { programs: assignments.map { |assignment| { id: assignment.platform_program_id, title: assignment.platform_program.title } },
      mentees: mentees.count, completed_sessions: completed.count, rating: reviews.average(:rating)&.to_f&.round(1) }
  end
  def call
    now = Time.current.in_time_zone(SystemSetting.config['timezone'])
    since = now - 6.months
    previous = (now - 12.months)...since
    recent = since..now
    current_sessions = completed.where(scheduled_at: recent)
    old_sessions = completed.where(scheduled_at: previous)
    current_rating = reviews.where(created_at: recent).average(:rating)&.to_f
    previous_rating = reviews.where(created_at: previous).average(:rating)&.to_f
    assigned_users = User.where(id: mentees.where.not(management_status: %w[inactive suspended graduated]).select(:user_id), is_active: true)
    engaged = assigned_users.where(last_active_at: 30.days.ago..Time.current).count
    assigned_count = assigned_users.count
    application = @user.mentor_application
    profile = @user.mentor_profile
    education = profile&.education.is_a?(Array) ? profile.education.filter_map do |record|
      next unless record.is_a?(Hash)
      { degree: record['degree'].to_s, institution: record['institution'].to_s, year: record['year'].to_s }
    end : []
    certificates = @user.achievement_awards.active.where(kind: 'certificate').order(awarded_at: :desc).limit(30).map { |award| { title: award.title, awarded_at: award.awarded_at.iso8601 } }
    engagement = assigned_count.zero? ? nil : (engaged * 100.0 / assigned_count).round
    { location: [@user.profile&.city, @user.profile&.country].compact_blank.join(', '),
      education: education, certificates: certificates,
      application: application && application.status != 'draft' ? { id: application.id, status: application.status, reviewed_at: application.reviewed_at&.iso8601 } : nil,
      background_checked: nil,
      stats: { mentees: mentees.count, sessions: completed.count, programs: assignments.count, rating: summary[:rating], review_count: reviews.count, engagement: engagement },
      performance: { from: since.to_date.iso8601, to: now.to_date.iso8601,
        mentee_change: AdminReportingPeriod.change(current_sessions.distinct.count(:mentee_id), old_sessions.distinct.count(:mentee_id)),
        session_change: AdminReportingPeriod.change(current_sessions.count, old_sessions.count),
        rating: current_rating&.round(1), rating_change: current_rating && previous_rating ? (current_rating - previous_rating).round(1) : nil,
        engagement: engagement,
        trend: 5.downto(0).map do |offset|
          start = now.beginning_of_month - offset.months
          range = start...[start + 1.month, now].min
          scope = completed.where(scheduled_at: range)
          { month: start.to_date.iso8601, sessions: scope.count, mentees: scope.distinct.count(:mentee_id) }
        end },
      sessions: session_rows(@user.mentor_bookings.order(scheduled_at: :desc).limit(3)),
      reviews: review_rows(reviews.order(created_at: :desc).limit(1)) }
  end
  def section(kind, page, query)
    term = "%#{ActiveRecord::Base.sanitize_sql_like(query.to_s.strip.first(150))}%"
    case kind
    when 'sessions'
      scope = @user.mentor_bookings.joins(:service)
      scope = scope.where('COALESCE(bookings.session_title, services.title) ILIKE ?', term) if query.present?
      paginate(scope.order(scheduled_at: :desc, id: :desc), page) { |rows| session_rows(rows) }
    when 'mentees'
      scope = User.where(id: mentees.select(:user_id))
      scope = scope.where('full_name ILIKE :term OR email ILIKE :term', term: term) if query.present?
      paginate(scope.order(:full_name, :id), page) do |rows|
        profiles = mentees.where(user_id: rows.map(&:id)).index_by(&:user_id)
        rows.includes(:profile, avatar_attachment: :blob).map do |user|
          profile = profiles[user.id]
          { id: user.id, name: user.full_name, email: user.email, avatar: user.avatar_url,
            status: user.is_active? ? profile.management_status : profile.management_status == 'suspended' ? 'suspended' : 'inactive',
            school: profile.school, joined_at: profile.created_at.iso8601 }
        end
      end
    when 'programs'
      scope = PlatformProgram.where(id: assignments.select(:platform_program_id))
      scope = scope.where('title ILIKE ?', term) if query.present?
      paginate(scope.order(:title, :id), page) { |rows| rows.map { |program| { id: program.id, title: program.title, description: program.description, status: program.status, starts_on: program.starts_on, ends_on: program.ends_on } } }
    when 'reviews'
      scope = reviews
      scope = scope.where('comment ILIKE ?', term) if query.present?
      paginate(scope.order(created_at: :desc, id: :desc), page) { |rows| review_rows(rows) }
    when 'activity'
      scope = AdministrationAudit.where(target_type: 'User', target_id: @user.id)
      scope = scope.where('action ILIKE ? OR actor_name ILIKE ?', term, term) if query.present?
      paginate(scope.order(created_at: :desc, id: :desc), page) { |rows| rows.as_json(only: %i[id action actor_name created_at]) }
    else raise Administration::Rejected.new('Choose sessions, mentees, programs, reviews or activity', :unprocessable_entity)
    end
  end
  private
  def paginate(scope, page)
    total = scope.count
    rows = scope.limit(10).offset((page - 1) * 10)
    { items: yield(rows), meta: { page: page, per_page: 10, total: total, total_pages: (total / 10.0).ceil } }
  end
  def session_rows(scope)
    rows = scope.includes(:service, :platform_program).to_a
    attendees = BookingParticipant.where(booking_id: rows.map(&:id), user_id: User.with_role('mentee').select(:id)).group(:booking_id).count
    rows.map { |booking| { id: booking.id, title: booking.session_title.presence || booking.service.title, program: booking.platform_program&.title,
      scheduled_at: booking.scheduled_at.iso8601, attendees: attendees.fetch(booking.id, 0), status: booking.status, duration: booking.duration } }
  end
  def review_rows(scope)
    scope.includes(:service, booking: :platform_program, mentee: [:profile, avatar_attachment: :blob]).map do |review|
      { id: review.id, name: review.mentee.full_name, avatar: review.mentee.avatar_url, rating: review.rating, comment: review.comment,
        program: review.booking.platform_program&.title, created_at: review.created_at.iso8601 }
    end
  end
end
