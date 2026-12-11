require 'csv'
class Api::V1::AdminMentorsController < ApplicationController
  before_action :require_admin!
  before_action -> { Administration.authorize!(current_user, 'users.read') }
  before_action { response.headers['Cache-Control'] = 'private, no-store' }
  rescue_from ActiveRecord::RecordNotUnique, with: -> { render_error('Email or phone number is already registered', :unprocessable_entity) }

  def create
    user = nil
    Administration.transaction do
      current_user.reload
      Administration.authorize!(current_user, 'users.create')
      source = params.require(:profile)
      raise Administration::Rejected.new('Mentor details must be an object', :unprocessable_entity) unless source.is_a?(ActionController::Parameters)
      account = source.require(:account)
      raise Administration::Rejected.new('Contact details must be an object', :unprocessable_entity) unless account.is_a?(ActionController::Parameters)
      role = Role.all.find { |item| item.canonical_name == 'mentor' }
      raise Administration::Rejected.new('Configure the Mentor role first.', :unprocessable_entity) unless role
      attributes = account.permit(:full_name, :email, :phone_number, :affiliation, :password).to_h
      attributes['phone_number'] = ApplicationPhoneNumber.normalize(attributes['phone_number'])
      raise Administration::Rejected.new('Enter a valid phone number with its country code.', :unprocessable_entity) unless attributes['phone_number'].match?(ApplicationPhoneNumber::FORMAT)
      user = AdminUserManagement.save!(current_user, attributes.merge('role_ids' => [role.id], 'primary_role_id' => role.id, 'is_active' => true, 'is_verified' => false))
      %i[skills languages mentorship_formats].each do |key|
        next unless source.key?(key)
        value = source[key]
        raise Administration::Rejected.new("#{key.to_s.humanize} must contain up to 30 nonempty choices", :unprocessable_entity) unless value.is_a?(Array) && value.size <= 30 && value.all? { |item| item.is_a?(String) && item.strip.present? && item.length <= 100 }
      end
      fields = source.permit(:title, :bio, :industry, :years_of_experience, languages: [], mentorship_formats: []).to_h
      profile = user.build_mentor_profile(fields.merge(is_verified: false, is_published: false, accepting_bookings: false, currency: SystemSetting.config['currency'], timezone: SystemSetting.config['timezone']))
      profile.save!
      profile.skills = source[:skills].map(&:strip).uniq.map { |name| Skill.find_or_create_by!(name: name) } if source.key?(:skills)
      Administration.audit!(current_user, 'mentor.created', user, { title: profile.title, skills: profile.skills.pluck(:name) })
    end
    render json: serialize(user.reload), status: :created
  end

  def index
    query = AdminMentorQuery.new(params)
    scope = query.filtered
    count = scope.count
    rows = query.ordered(scope)
      .includes(:role, :additional_roles, :profile, avatar_attachment: :blob, mentor_profile: [:skills, avatar_attachment: :blob])
      .limit(query.per_page).offset((query.page - 1) * query.per_page).to_a
    ids = rows.map(&:id)
    programs = ProgramMentorAssignment.active.where(user_id: ids).includes(:platform_program).group_by(&:user_id)
    mentees = MenteeProfile.where(assigned_mentor_id: ids).group(:assigned_mentor_id).count
    sessions = Booking.where(mentor_id: ids, status: 'completed').group(:mentor_id).count
    ratings = Review.where(mentor_id: ids).group(:mentor_id).average(:rating)
    render json: { items: rows.map { |user| serialize(user).merge(
      programs: programs.fetch(user.id, []).map { |assignment| { id: assignment.platform_program_id, title: assignment.platform_program.title } },
      mentees: mentees.fetch(user.id, 0), completed_sessions: sessions.fetch(user.id, 0), rating: ratings[user.id]&.to_f&.round(1)) },
      meta: { page: query.page, per_page: query.per_page, total: count, total_pages: (count / query.per_page.to_f).ceil },
      capabilities: { create: current_user.management_permission?('users.create'),
        export: current_user.management_permission?('users.export'), import: current_user.management_permission?('users.import') && current_user.management_permission?('users.create'),
        assign: current_user.management_permission?('dashboard.manage') && current_user.management_permission?('users.update') } }.merge(query.report)
  end

  def verification
    source = params.require(:verification)
    return render_error('Verification must be an object', :unprocessable_entity) unless source.is_a?(ActionController::Parameters)
    user = User.with_role('mentor').find(params[:id])
    AdminMemberVerification.call(current_user, user, source, kind: 'mentor')
    render json: serialize(user.reload)
  end

  def show
    user = User.with_role('mentor').includes(:role, :additional_roles, :profile, :mentor_application, avatar_attachment: :blob, mentor_profile: [:skills, avatar_attachment: :blob]).find(params[:id])
    details = AdminMentorDetails.new(user)
    render json: details.call.merge(mentor: serialize(user).merge(details.summary))
  end

  def records
    user = User.with_role('mentor').find(params[:id])
    page = params.fetch(:page, '1').to_s
    return render_error('Choose a valid page', :unprocessable_entity) unless page.match?(/\A[1-9]\d{0,4}\z/)
    render json: AdminMentorDetails.new(user).section(params[:kind], page.to_i, params[:q])
  end

  def avatar
    Administration.transaction do
      current_user.reload
      Administration.authorize!(current_user, 'users.update')
      user = User.with_role('mentor').lock.find(params[:id])
      Administration.manage_user!(current_user, user)
      profile = user.mentor_profile
      raise Administration::Rejected.new('Complete the mentor profile before uploading a photo.', :unprocessable_entity) unless profile
      profile.lock!
      raise Administration::Rejected.new('This mentor profile changed. Reload before uploading.', :conflict) unless params[:version] == profile.updated_at.iso8601(6)
      file = params[:avatar]
      unless file.is_a?(ActionDispatch::Http::UploadedFile) && file.size <= 5.megabytes && MentorProfile::AVATAR_CONTENT_TYPES.include?(Marcel::MimeType.for(file.tempfile))
        raise Administration::Rejected.new('Choose a JPEG, PNG or WebP image up to 5 MB.', :unprocessable_entity)
      end
      profile.avatar = file
      profile.save!
      profile.touch
      Administration.audit!(current_user, 'mentor.photo_updated', user, { photo_changed: true })
      render json: serialize(user)
    end
  end

  def options
    render json: { skills: Skill.where(id: MentorSkill.joins(:mentor_profile).where(mentor_profiles: { user_id: User.with_role('mentor').select(:id) }).select(:skill_id)).order(:name).pluck(:id, :name).map { |id, name| { id: id, name: name } },
      programs: PlatformProgram.order(:title).pluck(:id, :title, :status).map { |id, title, status| { id: id, title: title, status: status } } }
  end

  def export
    Administration.authorize!(current_user, 'users.export')
    query = AdminMentorQuery.new(params)
    scope = query.filtered
    scope = scope.where(id: selected_ids) if params[:mentor_ids].present?
    report = AdminMemberExport.new(kind: 'mentor', scope: query.ordered(scope), params: params, actor: current_user)
    content = report.content
    Administration.audit!(current_user, 'mentors.exported', current_user, { count: report.count, format: report.format })
    send_data content, type: report.content_type, filename: report.filename, disposition: 'attachment'
  end

  def import_template
    Administration.authorize!(current_user, 'users.import')
    send_data CSV.generate_line(AdminUserImport::HEADERS), type: 'text/csv', filename: 'nishiohub-mentor-template.csv'
  end

  def import_preview
    Administration.authorize!(current_user, 'users.import')
    render json: AdminUserImport.new(params[:file], required_role: 'mentor').preview
  end

  def import_mentors
    imported = 0
    Administration.transaction do
      current_user.reload
      Administration.authorize!(current_user, 'users.import')
      Administration.authorize!(current_user, 'users.create')
      batch = AdminUserImport.new(params[:file], required_role: 'mentor')
      preview = batch.preview
      return render json: preview.merge(detail: 'Correct all CSV errors before importing'), status: :unprocessable_entity unless preview[:valid]
      batch.validated_rows.each do |row|
        user = User.new(row.except('password'))
        user.password = row['password']
        user.save!
        Administration.audit!(current_user, 'mentor.imported', user, { role_id: user.role_id })
        imported += 1
      end
    end
    render json: { imported: imported }, status: :created
  end

  def bulk_status
    ids = selected_ids
    status = params[:status].to_s
    return render_error('Choose active, inactive or suspended status', :unprocessable_entity) unless %w[active inactive suspended].include?(status)
    return render_error('Supply the displayed account revisions', :unprocessable_entity) unless params[:versions].is_a?(ActionController::Parameters)
    Administration.transaction do
      current_user.reload
      Administration.authorize!(current_user, 'users.status')
      users = User.with_role('mentor').where(id: ids).order(:id).lock.to_a
      raise ActiveRecord::RecordNotFound unless users.size == ids.size
      users.each do |user|
        profile = user.mentor_profile
        if status == 'suspended' && !profile
          raise Administration::Rejected.new('Complete the mentor profile before marking it suspended. You can deactivate the account instead.', :unprocessable_entity)
        end
        AdminUserManagement.status!(current_user, user, status == 'active', params[:versions][user.id.to_s])
        if profile && profile.management_status != status
          profile.update!(management_status: status)
          user.touch
        end
        Administration.audit!(current_user, 'mentor.status_changed', user, { status: status })
      end
    end
    render json: { updated: ids.size }
  end

  def assign_programs
    Administration.transaction do
      current_user.reload
      Administration.authorize!(current_user, 'users.update')
      Administration.authorize!(current_user, 'dashboard.manage')
      user = User.with_role('mentor').lock.find(params[:id])
      Administration.manage_user!(current_user, user)
      AdminUserManagement.revision!(user, params[:lock_version])
      ids = AdminProgramManagement.ids!(params[:program_ids], allow_empty: true)
      existing = ProgramMentorAssignment.active.where(user_id: user.id).pluck(:platform_program_id)
      raise Administration::Rejected.new('Choose active programs for new assignments', :unprocessable_entity) unless PlatformProgram.active.where(id: ids - existing).count == (ids - existing).size
      ProgramMentorAssignment.where(user_id: user.id).where.not(platform_program_id: ids).update_all(is_active: false, updated_at: Time.current)
      ids.each { |id| ProgramMentorAssignment.find_or_initialize_by(user_id: user.id, platform_program_id: id).update!(is_active: true) }
      user.touch
      Administration.audit!(current_user, 'mentor.programs_assigned', user, { program_ids: ids })
    end
    head :no_content
  end

  def update
    Administration.transaction do
      current_user.reload
      Administration.authorize!(current_user, 'users.update')
      user = User.with_role('mentor').lock.find(params[:id])
      Administration.manage_user!(current_user, user)
      profile = user.mentor_profile
      profile.lock! if profile
      source = params.require(:profile)
      raise Administration::Rejected.new('Mentor profile must be an object', :unprocessable_entity) unless source.is_a?(ActionController::Parameters)
      version = profile&.updated_at&.iso8601(6)
      unless source.key?(:version) && source[:version] == version
        raise Administration::Rejected.new('This mentor profile changed. Close the editor and reload before saving.', :conflict)
      end
      %i[skills languages mentorship_formats].each do |key|
        next unless source.key?(key)
        value = source[key]
        unless value.is_a?(Array) && value.size <= 30 && value.all? { |item| item.is_a?(String) && item.strip.present? && item.length <= 100 }
          raise Administration::Rejected.new("#{key.to_s.humanize} must contain up to 30 nonempty choices", :unprocessable_entity)
        end
      end
      # Verification changes require the dedicated verification or application review action.
      profile ||= user.build_mentor_profile(is_verified: false, is_published: false, accepting_bookings: false, currency: SystemSetting.config['currency'], timezone: SystemSetting.config['timezone'])
      attributes = source.permit(:title, :bio, :industry, :years_of_experience, :is_published, :accepting_bookings, languages: [], mentorship_formats: []).to_h
      %w[is_published accepting_bookings].each do |key|
        if attributes.key?(key) && ![true, false].include?(attributes[key])
          raise Administration::Rejected.new('Publication and booking choices must be true or false', :unprocessable_entity)
        end
      end
      if source.key?(:account)
        account = source[:account]
        raise Administration::Rejected.new('Contact details must be an object', :unprocessable_entity) unless account.is_a?(ActionController::Parameters)
        user = AdminUserManagement.save!(current_user, account.permit(:full_name, :email, :phone_number, :affiliation, :lock_version).to_h, target: user)
      end
      profile.assign_attributes(attributes)
      profile.save!
      if source.key?(:skills)
        profile.skills = source[:skills].map(&:strip).uniq.map { |name| Skill.find_or_create_by!(name: name) }
      end
      profile.touch
      Administration.audit!(current_user, 'mentor.profile_updated', user, attributes.merge('skills' => profile.skills.pluck(:name)))
      render json: serialize(user.reload)
    end
  end

  private

  def selected_ids
    AdminProgramManagement.ids!(params[:mentor_ids])
  end

  def state(user)
    return 'active' if user.is_active?
    user.mentor_profile&.management_status == 'suspended' ? 'suspended' : 'inactive'
  end

  def serialize(user)
    profile = user.mentor_profile
    avatar = profile&.avatar&.attached? ? rails_storage_proxy_path(profile.avatar.blob, only_path: true) : user.avatar_url
    AdminUserSerializer.new(user, actor: current_user).as_json.merge(
      avatar: avatar, status: state(user),
      profile: profile && { title: profile.title, bio: profile.bio, industry: profile.industry,
        years_of_experience: profile.years_of_experience, skills: profile.skills.map(&:name), languages: profile.languages,
        mentorship_formats: profile.mentorship_formats, is_verified: profile.is_verified, is_published: profile.is_published,
        accepting_bookings: profile.accepting_bookings, version: profile.updated_at.iso8601(6) },
      publicly_visible: user.is_active? && !!profile&.is_verified && !!profile&.is_published)
  end
end
