class Api::V1::MentorshipController < ApplicationController
  before_action :require_mentor!

  def show
    bookings = current_user.mentor_bookings.includes(
      :review, service: [:category, :reviews],
      mentee: [:profile, :mentee_profile],
      mentor: [:profile, { mentor_profile: :skills }, :services, :mentor_reviews]
    ).order(:scheduled_at).to_a
    mentees = MentorMenteeQuery.new(current_user).summary_rows
    completed = bookings.select { |booking| booking.status == "completed" }
    reviews = current_user.mentor_reviews
    render json: {
      dashboard: dashboard_report(bookings),
      mentor: MentorSerializer.new(current_user).as_json,
      stats: {
        mentees: mentees.size,
        sessions: completed.size,
        hours: (completed.sum(&:duration) / 60.0).round(1),
        active_goals: current_user.mentor_goals.kept.where(completed: false).count,
        completed_goals: current_user.mentor_goals.kept.where(completed: true).count,
        rating: reviews.average(:rating)&.round(1)&.to_f,
        review_count: reviews.size
      },
      mentees: mentees,
      sessions: bookings.map { |booking| BookingSerializer.new(booking).as_json },
      programmes: current_user.services.active.order(:title).map { |service| ServiceSerializer.new(service).as_json },
      goals: current_user.mentor_goals.kept.order(:created_at).as_json(only: %i[id title completed]),
      resources: current_user.mentorship_resources.order(created_at: :desc).as_json(only: %i[id title url])
    }
  end

  def create_goal
    goal = current_user.mentor_goals.create!(params.require(:goal).permit(:title))
    render json: goal.as_json(only: %i[id title completed]), status: :created
  end

  def update_goal
    goal = current_user.mentor_goals.kept.find(params[:id])
    goal.update!(params.require(:goal).permit(:completed))
    render json: goal.as_json(only: %i[id title completed])
  end

  def create_resource
    resource = current_user.mentorship_resources.create!(params.require(:resource).permit(:title, :url))
    render json: resource.as_json(only: %i[id title url]), status: :created
  end

  def destroy_resource
    current_user.mentorship_resources.find(params[:id]).destroy!
    head :no_content
  end

  private

  def dashboard_report(bookings)
    zone = Time.find_zone!(SystemSetting.config['timezone'].presence || 'Africa/Kampala')
    now = Time.current.in_time_zone(zone)
    connected = bookings.reject { |booking| booking.status == 'cancelled' }
    months = 6.times.map do |index|
      first = now.beginning_of_month - (5 - index).months
      rows = connected.select { |booking| booking.scheduled_at.in_time_zone(zone).between?(first, first.end_of_month) }
      completed = rows.count { |booking| booking.status == 'completed' }
      { month: first.strftime('%Y-%m'), label: first.strftime('%b'), sessions: rows.size,
        completed: completed, progress: rows.empty? ? nil : (completed * 100.0 / rows.size).round }
    end
    activities = bookings.map do |booking|
      { id: "session-#{booking.id}", kind: 'session', title: "Session #{booking.status}: #{booking.session_title.presence || booking.service.title}",
        at: booking.updated_at.iso8601, to: "/mentor/sessions/#{booking.id}" }
    end
    activities += current_user.mentor_goals.kept.order(updated_at: :desc).limit(6).map do |goal|
      { id: "goal-#{goal.id}", kind: 'goal', title: "Goal #{goal.completed ? 'completed' : 'updated'}: #{goal.title}",
        at: goal.updated_at.iso8601, to: '/mentor/mentorship#mentor-goals' }
    end
    activities += current_user.mentorship_resources.order(created_at: :desc).limit(6).map do |resource|
      { id: "resource-#{resource.id}", kind: 'resource', title: "Resource added: #{resource.title}",
        at: resource.created_at.iso8601, to: '/mentor/mentorship?tab=resources' }
    end
    { timezone: zone.name, sessions_this_month: connected.count { |booking| booking.scheduled_at.in_time_zone(zone).between?(now.beginning_of_month, now.end_of_month) },
      months: months, activities: activities.sort_by { |activity| activity[:at] }.reverse.first(12) }
  end
end
