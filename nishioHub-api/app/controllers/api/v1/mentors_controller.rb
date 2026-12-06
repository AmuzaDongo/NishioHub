class Api::V1::MentorsController < ApplicationController
  before_action :authenticate_user!, only: %i[me update_me stats create_availability update_availability destroy_availability]
  before_action :require_mentor!, only: %i[me update_me stats create_availability update_availability destroy_availability]
  before_action :authenticate_user!, only: %i[bookmarks save_bookmark remove_bookmark]
  before_action :set_mentor, only: %i[show availability reviews]

  def index
    base = discovery_scope
    scope = base
    q = params[:q].to_s.strip.first(150)
    if q.present?
      scope = scope.where("users.full_name ILIKE :q OR users.bio ILIKE :q OR mentor_profiles.title ILIKE :q OR mentor_profiles.industry ILIKE :q OR users.id IN (SELECT mp.user_id FROM mentor_profiles mp JOIN mentor_skills ms ON ms.mentor_profile_id=mp.id JOIN skills ON skills.id=ms.skill_id WHERE skills.name ILIKE :q)", q: "%#{User.sanitize_sql_like(q)}%")
    end
    scope = scope.where(id: MentorProfile.joins(:skills).where(skills: {name: params[:skill]}).select(:user_id)) if params[:skill].present?
    scope = scope.where(mentor_profiles: {industry: params[:industry]}) if params[:industry].present?
    experiences = choices(:experience, %w[2_5 6_10 10_plus])
    if experiences.any?
      expressions = {'2_5'=>'mentor_profiles.years_of_experience BETWEEN 2 AND 5', '6_10'=>'mentor_profiles.years_of_experience BETWEEN 6 AND 10', '10_plus'=>'mentor_profiles.years_of_experience > 10'}
      scope = scope.where(experiences.map { |key| expressions.fetch(key) }.join(' OR '))
    end
    formats = choices(:formats, %w[online in_person hybrid])
    scope = scope.where("jsonb_exists_any(mentor_profiles.mentorship_formats, ARRAY[?]::text[])", formats) if formats.any?
    availability = choices(:availability, %w[available this_week])
    if availability.any?
      scope = scope.where(mentor_profiles: {accepting_bookings: true})
      scope = scope.where(id: week_slots.select(:mentor_id)) unless availability.include?('available')
    end
    scope = scope.where(mentor_profiles: {accepting_bookings: true}) if params[:available] == 'true'
    sort = params.fetch(:sort, 'relevant')
    order = case sort
    when 'relevant' then Arel.sql('mentor_profiles.is_verified DESC, mentor_profiles.accepting_bookings DESC, users.id DESC')
    when 'rating' then Arel.sql('(SELECT AVG(reviews.rating) FROM reviews WHERE reviews.mentor_id=users.id) DESC NULLS LAST, users.id DESC')
    when 'experience' then Arel.sql('mentor_profiles.years_of_experience DESC, users.id DESC')
    when 'name' then {full_name: :asc, id: :asc}
    when 'newest' then {created_at: :desc, id: :desc}
    when 'price_low' then Arel.sql('mentor_profiles.hourly_rate ASC NULLS LAST, users.id DESC')
    when 'price_high' then Arel.sql('mentor_profiles.hourly_rate DESC NULLS LAST, users.id DESC')
    else raise Administration::Rejected.new('Choose a valid sort order', :unprocessable_entity)
    end
    page = positive_number(:page, 1, 10000)
    size = positive_number(:per_page, 8, 100)
    total = scope.count
    mentors = scope.order(order).offset((page-1)*size).limit(size).includes(:profile, :availability_slots, mentor_profile: :skills, services: :category, mentor_reviews: :mentee)
    render json: {mentors: mentors.map { |mentor| MentorSerializer.new(mentor).as_json },
      meta: {page: page, per_page: size, total: total, total_pages: (total.to_f/size).ceil},
      filters: {skills: Skill.where(id: MentorSkill.where(mentor_profile_id: MentorProfile.where(user_id: base.select(:id)).select(:id)).select(:skill_id)).order(:name).pluck(:name),
        industries: base.where.not(mentor_profiles: {industry: [nil,'']}).distinct.order('mentor_profiles.industry').pluck('mentor_profiles.industry'),
        experience: {'2_5'=>base.where('mentor_profiles.years_of_experience BETWEEN 2 AND 5').count, '6_10'=>base.where('mentor_profiles.years_of_experience BETWEEN 6 AND 10').count, '10_plus'=>base.where('mentor_profiles.years_of_experience > 10').count},
        formats: %w[online in_person hybrid].index_with { |format| base.where('mentor_profiles.mentorship_formats @> ?::jsonb', [format].to_json).count },
        availability: {available: base.where(mentor_profiles: {accepting_bookings: true}).count, this_week: base.where(mentor_profiles: {accepting_bookings: true}).where(id: week_slots.select(:mentor_id)).count}}}
  end

  def bookmarks
    response.headers['Cache-Control']='private, no-store'
    render json: {mentor_ids: discovery_scope.where(id: current_user.mentor_bookmarks.select(:mentor_id)).pluck(:id)}
  end
  def save_bookmark
    mentor = discovery_scope.find(params[:id])
    mentor.with_lock do
      raise ActiveRecord::RecordNotFound unless discovery_scope.exists?(id: mentor.id)
      current_user.mentor_bookmarks.find_or_create_by!(mentor: mentor)
    end
    head :no_content
  end
  def remove_bookmark
    current_user.mentor_bookmarks.where(mentor_id: params[:id]).destroy_all
    head :no_content
  end

  def show
    programs=PlatformProgram.active.where(id: ProgramMentorAssignment.active.where(user_id: @mentor.id).select(:platform_program_id)).order(:title,:id)
    resources=PlatformResource.kept.where(created_by_id: @mentor.id,published:true,archived:false,visibility:'platform').order(published_at: :desc,id: :desc)
    render json: MentorSerializer.new(@mentor, include_details: true).as_json.merge(
      mentees_supported: @mentor.mentor_bookings.where(status:'completed').distinct.count(:mentee_id),
      programs: programs.limit(50).as_json(only:%i[id title description delivery_mode]), programs_count: programs.count,
      resources: resources.limit(50).as_json(only:%i[id title description resource_type]), resources_count: resources.count), status: :ok
  end

  def me
    render json: MentorSerializer.new(current_user, include_details: true).as_json, status: :ok
  end

  def update_me
    profile = current_user.mentor_profile || current_user.build_mentor_profile
    profile.assign_attributes(mentor_profile_params)

    if profile.save
      sync_skills(profile, params[:skills]) if params.key?(:skills)
      update_location(params[:location]) if params[:location].present?
      render json: MentorSerializer.new(current_user.reload, include_details: true).as_json, status: :ok
    else
      render_error(profile.errors.full_messages, :unprocessable_entity)
    end
  end

  def stats
    bookings = current_user.mentor_bookings
    completed = bookings.where(status: "completed")

    render json: {
      totalEarnings: completed.sum(:total_price).to_f,
      completedSessions: completed.count,
      activeServices: current_user.services.active.count,
      uniqueMentees: bookings.distinct.count(:mentee_id),
      upcomingSessions: bookings.where("scheduled_at >= ?", Time.current).where.not(status: "cancelled").count
    }, status: :ok
  end

  def availability
    slots = @mentor.availability_slots.available.order(:starts_at)
    render json: { availability: slots.map { |slot| AvailabilitySlotSerializer.new(slot).as_json } }, status: :ok
  end

  def create_availability
    slot = current_user.availability_slots.new(availability_params)

    if slot.save
      render json: AvailabilitySlotSerializer.new(slot).as_json, status: :created
    else
      render_error(slot.errors.full_messages, :unprocessable_entity)
    end
  end

  def update_availability
    slot = current_user.availability_slots.find_by(id: params[:slot_id])
    return render_error("Availability slot not found", :not_found) if slot.nil?

    if slot.update(availability_params)
      render json: AvailabilitySlotSerializer.new(slot).as_json, status: :ok
    else
      render_error(slot.errors.full_messages, :unprocessable_entity)
    end
  end

  def destroy_availability
    slot = current_user.availability_slots.find_by(id: params[:slot_id])
    return render_error("Availability slot not found", :not_found) if slot.nil?

    slot.destroy!
    render json: { detail: "Availability slot deleted" }, status: :ok
  end

  def reviews
    reviews = @mentor.mentor_reviews.includes(:mentee).order(created_at: :desc)
    render json: { reviews: reviews.map { |review| ReviewSerializer.new(review).as_json } }, status: :ok
  end

  private

  def discovery_scope
    User.with_role('mentor').where(is_active: true).joins(:mentor_profile).where(mentor_profiles: {is_published: true})
  end
  def week_slots = AvailabilitySlot.available.where(starts_at: ..7.days.from_now)
  def choices(key, allowed)
    value = params[key]
    raise Administration::Rejected.new("Invalid #{key}", :unprocessable_entity) if value.is_a?(ActionController::Parameters)
    list = Array(value).flat_map { |item| item.to_s.split(',') }.reject(&:blank?).uniq
    raise Administration::Rejected.new("Invalid #{key}", :unprocessable_entity) if (list-allowed).any?
    list
  end
  def positive_number(key, default, maximum)
    value=params.fetch(key,default).to_s
    raise Administration::Rejected.new("Invalid #{key}", :unprocessable_entity) unless value.match?(/\A[1-9]\d*\z/) && value.to_i <= maximum
    value.to_i
  end

  def set_mentor
    @mentor = User.with_role('mentor').where(is_active:true).joins(:mentor_profile).where(mentor_profiles:{is_published:true})
                  .includes(:profile, :availability_slots, mentor_profile: :skills, services: :category, mentor_reviews: :mentee)
                  .find_by(id: params[:id])
    render_error("Mentor not found", :not_found) if @mentor.nil?
  end

  def mentor_profile_params
    params.permit(
      :title, :years_of_experience, :hourly_rate, :accepting_bookings,
      :industry,
      mentorship_formats: [],
      languages: [],
      education: %i[degree institution year],
      experience: %i[title company period description]
    )
  end

  def availability_params
    params.permit(:starts_at, :ends_at)
  end

  def sync_skills(profile, names)
    names = Array(names).map(&:to_s).map(&:strip).reject(&:blank?).uniq
    profile.skills = names.map { |name| Skill.find_or_create_by!(name: name) }
  end

  def update_location(location)
    profile = current_user.profile
    return if profile.nil?

    city, country = location.to_s.split(",").map(&:strip)
    profile.update(city: city.presence || profile.city, country: country.presence || profile.country)
  end
end
