class AdminUserDetails
  def initialize(user, actor, params = {})
    @user, @actor, @params = user, actor, params
  end

  def call
    page = @params.fetch(:activity_page, '1').to_s
    raise Administration::Rejected.new('Choose a valid activity page', :unprocessable_entity) unless page.match?(/\A[1-9]\d{0,4}\z/)
    history = AdministrationAudit.where(target_type: 'User', target_id: @user.id)
    search = @params[:activity_q].to_s.strip.first(150)
    if search.present?
      term = "%#{ActiveRecord::Base.sanitize_sql_like(search)}%"
      history = history.where('action ILIKE :term OR actor_name ILIKE :term', term: term)
    end
    total = history.count
    member_ids = ProgramMembership.active.where(user_id: @user.id).select(:platform_program_id)
    mentor_ids = ProgramMentorAssignment.active.where(user_id: @user.id).select(:platform_program_id)
    programs = PlatformProgram.where(id: member_ids).or(PlatformProgram.where(id: mentor_ids))
    sessions = Booking.where(mentor_id: @user.id).or(Booking.where(mentee_id: @user.id))
    profile = @user.profile
    {
      user: AdminUserSerializer.new(@user, actor: @actor).as_json,
      profile: { bio: @user.bio.presence || profile&.bio, location: @user.location.presence || [profile&.city, profile&.country].compact_blank.join(', '), website: @user.website },
      stats: { roles: @user.effective_roles.size, programs: programs.count, completed_sessions: sessions.where(status: 'completed').count,
        active_sign_ins: @user.refresh_tokens.where(revoked: false).where('expires_at > ?', Time.current).count },
      programs: programs.order(:title, :id).limit(8).map { |program| { id: program.id, title: program.title, status: program.status } },
      access: @actor.management_permission?('roles.read') ? Administration::PERMISSIONS.filter_map { |key, label| { key: key, label: label } if @user.management_permission?(key) } : nil,
      capabilities: { export: @actor.management_permission?('users.export'), manage_programs: @actor.management_permission?('dashboard.read'), message: @actor.id != @user.id },
      # Audit payloads can contain implementation details; the directory exposes
      # only the action, actor and timestamp, never credential or session values.
      history: history.order(id: :desc).limit(20).offset((page.to_i - 1) * 20).as_json(only: %i[id actor_name action created_at]),
      history_meta: { page: page.to_i, per_page: 20, total: total, total_pages: (total / 20.0).ceil }
    }
  end
end
