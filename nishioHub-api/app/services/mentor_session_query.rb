class MentorSessionQuery
  def initialize(actor, params = {})
    @actor, @params = actor, params
  end
  def base = @actor.mentor_bookings
  def filtered = admin_query.filtered.where(mentor_id: @actor.id)
  def ordered = admin_query.ordered(filtered)
  def admin_query = @admin_query ||= AdminSessionQuery.new(@params.except(:mentor_id))
  def rows(scope)
    bookings = scope.to_a
    serialized = AdminSessionQuery.rows(base.where(id: bookings.map(&:id))).index_by { |item| item[:id] }
    bookings.map do |booking|
      value = serialized.fetch(booking.id)
      value.merge(total_price: booking.total_price.to_f, payment_status: booking.payment_status,
        can_confirm: booking.status == 'pending' && booking.scheduled_at > Time.current && (booking.total_price.zero? || booking.payment_status == 'completed'),
        can_complete: value[:can_complete] && (booking.total_price.zero? || booking.payment_status == 'completed'))
    end
  end
  def row(booking)
    rows(base.where(id: booking.id)).first || raise(ActiveRecord::RecordNotFound)
  end
  def report
    now = Time.current.in_time_zone(SystemSetting.config['timezone'])
    registrations = BookingParticipant.where(booking_id: base.where.not(status: 'cancelled').select(:id))
    { stats: { total: base.count, completed: base.where(status: 'completed').count,
        upcoming: base.where(status: %w[pending confirmed], scheduled_at: now..).count,
        attendees: registrations.count, pending: base.where(status: 'pending').count },
      distribution: base.group(Arel.sql(AdminSessionQuery.status_sql)).count.map { |key, count| { key: key, count: count } },
      trend: 5.downto(0).map do |index|
        start = now.beginning_of_month - index.months
        { month: start.to_date.iso8601, attendance: registrations.where(attended: true, booking_id: base.where(scheduled_at: start...[start + 1.month, now].min).select(:id)).count }
      end }
  end
  def detail(booking)
    query = SessionDetailsQuery.new(booking)
    recording = booking.session_assets.active.where(kind: 'recording').with_attached_file.order(created_at: :desc).first
    row(booking).merge(query.metadata).merge(summary: query.summary,
      participants: booking.booking_participants.includes(:user).order(:id).map { |person| { id: person.user_id, name: person.user.full_name } },
      objectives: booking.objectives, tags: booking.session_tags, preview_recording: recording && SessionDetailsQuery.asset(recording),
      timezone: SystemSetting.config['timezone'], capabilities: { schedule: SystemSetting.config['matching_enabled'] && @actor.is_active?, manage: @actor.is_active? })
  end
end
