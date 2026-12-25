require 'csv'
class Api::V1::MentorSessionsController < ApplicationController
  before_action :require_mentor!
  before_action { response.headers['Cache-Control'] = 'private, no-store' }

  def index
    size = params.fetch(:per_page, 10).to_i
    raise Administration::Rejected.new('Choose 5, 10, 25 or 50 rows', :unprocessable_entity) unless [5, 10, 25, 50].include?(size)
    query = MentorSessionQuery.new(current_user, params)
    total = query.filtered.count
    rows = query.ordered.limit(size).offset((page - 1) * size).to_a
    render json: query.report.merge(items: query.rows(rows), meta: meta(total, size),
      programs: PlatformProgram.where(id: current_user.mentor_bookings.select(:platform_program_id)).order(:title).as_json(only: %i[id title]),
      capabilities: { schedule: SystemSetting.config['matching_enabled'] && current_user.is_active? }, timezone: SystemSetting.config['timezone'])
  end

  def show
    booking = own_booking
    render json: MentorSessionQuery.new(current_user).detail(booking)
  end

  def options
    term = "%#{ActiveRecord::Base.sanitize_sql_like(params[:q].to_s.strip.first(100))}%"
    mentees = MentorMenteeQuery.new(current_user).base.where(is_active: true).where('users.full_name ILIKE ?', term).order(:full_name).limit(30)
    render json: { mentees: mentees.map { |user| { id: user.id, name: user.full_name } },
      programs: PlatformProgram.active.where(id: ProgramMentorAssignment.active.where(user_id: current_user.id).select(:platform_program_id)).order(:title).as_json(only: %i[id title]),
      categories: Category.active.order(:name).as_json(only: %i[id name]), timezone: SystemSetting.config['timezone'] }
  end

  def create
    booking = MentorSessionManagement.save!(current_user, session_data)
    render json: MentorSessionQuery.new(current_user).detail(booking), status: :created
  end

  def update
    booking = MentorSessionManagement.save!(current_user, session_data, booking: own_booking)
    render json: MentorSessionQuery.new(current_user).detail(booking)
  end

  def status
    source = object(:session)
    booking = MentorSessionManagement.status!(current_user, own_booking, source[:status], source[:updated_at])
    render json: MentorSessionQuery.new(current_user).detail(booking)
  end

  def attendance
    source = object(:attendance)
    raise Administration::Rejected.new('Choose present, absent or unrecorded', :unprocessable_entity) unless source.key?(:attended)
    MentorSessionManagement.attendance!(current_user, own_booking, params[:participant_id], source[:attended], source[:updated_at])
    head :no_content
  end

  def section
    booking = own_booking
    text = params[:q].to_s.strip.first(100)
    term = "%#{ActiveRecord::Base.sanitize_sql_like(text)}%"
    case params[:section]
    when 'attendees'
      scope = booking.booking_participants.joins(:user)
      scope = scope.where('users.full_name ILIKE ?', term) if text.present?
      total = scope.count
      items = scope.includes(user: [:profile, avatar_attachment: :blob]).order(:id).limit(20).offset((page - 1) * 20).map do |person|
        { id: person.id, user_id: person.user_id, name: person.user.full_name, avatar: person.user.avatar_url, attended: person.attended, recorded_at: person.recorded_at&.iso8601 }
      end
      visible_ids = MentorMenteeQuery.new(current_user).base.where(users: { id: items.map { |person| person[:user_id] } }).pluck('users.id')
      items.each { |person| person[:can_view] = visible_ids.include?(person[:user_id]) }
    when 'materials', 'recordings'
      scope = booking.session_assets.active.where(kind: params[:section] == 'materials' ? 'material' : 'recording')
      scope = scope.where('title ILIKE ?', term) if text.present?
      total = scope.count
      items = scope.with_attached_file.order(created_at: :desc).limit(20).offset((page - 1) * 20).map { |asset| SessionDetailsQuery.asset(asset) }
    when 'feedback'
      rows = SessionDetailsQuery.new(booking).feedback.select { |row| "#{row[:author]} #{row[:comment]}".downcase.include?(text.downcase) }
      total = rows.size; items = rows.slice((page - 1) * 20, 20) || []
    when 'notes'
      # Internal administrator notes and other authors' notes stay private.
      scope = booking.session_notes.where(author: current_user)
      scope = scope.where('body ILIKE ?', term) if text.present?
      total = scope.count
      items = scope.order(created_at: :desc).limit(20).offset((page - 1) * 20).map { |note| note.as_json(only: %i[id body created_at updated_at lock_version]) }
    else
      return render_error('Choose attendees, materials, recordings, feedback or notes', :unprocessable_entity)
    end
    render json: { items: items, meta: meta(total, 20) }
  end

  def add_asset
    source = object(:asset)
    Administration.transaction do
      booking = own_booking.lock!; MentorSessionManagement.authorize!(current_user, booking)
      raise Administration::Rejected.new('Keep at most 100 active assets per session', :unprocessable_entity) if booking.session_assets.active.count >= 100
      asset = booking.session_assets.new(source.permit(:kind, :title, :description, :url))
      if source[:file].present?
        validate_upload!(source[:file], source[:kind] == 'recording' ? SessionAsset::RECORDING_TYPES : SessionAsset::MATERIAL_TYPES, [SystemSetting.config['max_upload_mb'].to_i, source[:kind] == 'recording' ? 100 : 10].min.megabytes)
        asset.file.attach(source[:file])
      end
      asset.save!; booking.touch
      Administration.audit!(current_user, 'mentor.session_asset_added', booking, { asset_id: asset.id })
      render json: SessionDetailsQuery.asset(asset), status: :created
    end
  end

  def remove_asset
    Administration.transaction do
      booking = own_booking.lock!; MentorSessionManagement.authorize!(current_user, booking)
      asset = booking.session_assets.active.lock.find(params[:asset_id]); revision!(asset, params[:lock_version])
      asset.update!(is_active: false); booking.touch
      Administration.audit!(current_user, 'mentor.session_asset_removed', booking, { asset_id: asset.id })
    end
    head :no_content
  end

  def asset_access
    asset = own_booking.session_assets.active.find(params[:asset_id])
    raise ActiveRecord::RecordNotFound if asset.url.blank?
    render json: { url: asset.url }
  end

  def asset_file
    asset = own_booking.session_assets.active.find(params[:asset_id])
    raise ActiveRecord::RecordNotFound unless asset.file.attached?
    send_data asset.file.download, filename: asset.file.filename.to_s, type: asset.file.content_type, disposition: 'attachment'
  end

  def save_note
    source = object(:note)
    Administration.transaction do
      booking = own_booking.lock!; MentorSessionManagement.authorize!(current_user, booking)
      note = params[:note_id] ? booking.session_notes.where(author: current_user).lock.find(params[:note_id]) : booking.session_notes.new(author: current_user, author_name: current_user.full_name)
      revision!(note, source[:lock_version]) if note.persisted?
      note.update!(body: source[:body]); booking.touch
      Administration.audit!(current_user, 'mentor.session_note_saved', booking, { note_id: note.id })
    end
    head :no_content
  end

  def remove_note
    Administration.transaction do
      booking = own_booking.lock!; MentorSessionManagement.authorize!(current_user, booking)
      note = booking.session_notes.where(author: current_user).lock.find(params[:note_id]); revision!(note, params[:lock_version])
      note.destroy!; booking.touch
    end
    head :no_content
  end

  def cover
    source = object(:cover)
    Administration.transaction do
      booking = own_booking.lock!; MentorSessionManagement.authorize!(current_user, booking)
      AdminSessionManagement.revision!(booking, source[:updated_at])
      validate_upload!(source[:file], %w[image/jpeg image/png image/webp], 2.megabytes)
      booking.cover.attach(source[:file]); booking.touch
      Administration.audit!(current_user, 'mentor.session_cover_updated', booking, {})
    end
    show
  end

  def follow_up
    source = object(:follow_up)
    text, key = source[:message], source[:request_key]
    unless text.is_a?(String) && text.strip.length.between?(1, 2000) && key.is_a?(String) && key.match?(/\A[a-zA-Z0-9-]{16,64}\z/)
      return render_error('Write a message of 1–2000 characters with a valid request key', :unprocessable_entity)
    end
    result = nil
    Administration.transaction do
      booking = own_booking.lock!; MentorSessionManagement.authorize!(current_user, booking)
      unless booking.status.in?(%w[confirmed completed]) && booking.scheduled_at <= Time.current
        raise Administration::Rejected.new('Send a follow-up after a confirmed session has started', :unprocessable_entity)
      end
      prior = AdministrationAudit.where(target_type: 'Booking', target_id: booking.id, action: 'mentor.session_follow_up_sent').where("changeset ->> 'request_key' = ?", key).first
      if prior
        result = prior.changeset.slice('delivered', 'skipped')
      else
        raise Administration::Rejected.new('Platform notifications are disabled', :unprocessable_entity) unless SystemSetting.config['notifications_enabled']
        recipients = User.where(id: booking.booking_participants.select(:user_id), is_active: true)
        delivered = recipients.count do |person|
          Notification.deliver(user: person, source_key: "mentor-session-#{booking.id}-followup-#{key}", title: "Session Follow-up: #{booking.session_title || booking.service.title}", message: text.strip, category: 'mentorship', topic: 'mentorship', icon: 'users', href: '/bookings').present?
        end
        result = { delivered: delivered, skipped: booking.booking_participants.count - delivered }
        Administration.audit!(current_user, 'mentor.session_follow_up_sent', booking, result.merge(request_key: key))
      end
    end
    render json: result
  end

  def export
    scope = MentorSessionQuery.new(current_user, params).filtered
    raise Administration::Rejected.new('Filter to at most 10,000 sessions', :unprocessable_entity) if scope.count > 10000
    csv = CSV.generate do |out|
      out << %w[id title program scheduled_at duration format status attendees attended]
      scope.reorder(:id).find_in_batches(batch_size: 100) do |batch|
        AdminSessionQuery.rows(current_user.mentor_bookings.where(id: batch.map(&:id)).order(:id)).each do |row|
          out << [row[:id], row[:title], row.dig(:program, :title), row[:scheduled_at], row[:duration], row[:format], row[:display_status], row[:attendees], row[:attended]].map { |value| AdminUserQuery.csv_cell(value) }
        end
      end
    end
    send_data csv, type: 'text/csv; charset=utf-8', filename: 'nishiohub-my-sessions.csv', disposition: 'attachment'
  end

  private
  def own_booking = current_user.mentor_bookings.find(params[:id])
  def page = [[params.fetch(:page, 1).to_i, 1].max, 100000].min
  def meta(total, size) = { page: page, per_page: size, total: total, total_pages: (total.to_f / size).ceil }
  def object(key)
    source = params.require(key)
    raise Administration::Rejected.new("#{key} must be an object", :unprocessable_entity) unless source.is_a?(ActionController::Parameters)
    source
  end
  def session_data
    source = object(:session)
    %i[objectives tags mentee_ids].each do |key|
      raise Administration::Rejected.new("#{key} must be a list", :unprocessable_entity) if source.key?(key) && !source[key].is_a?(Array)
    end
    source.permit(:mentor_id, :title, :description, :category_id, :program_id, :scheduled_at, :duration, :format, :location, :meeting_url, :updated_at, mentee_ids: [], objectives: [], tags: []).to_h
  end
  def revision!(item, value)
    raise Administration::Rejected.new('This item changed. Reload before saving.', :conflict) unless value.to_s.match?(/\A\d+\z/) && value.to_i == item.lock_version
  end
  def validate_upload!(file, types, limit)
    unless file.is_a?(ActionDispatch::Http::UploadedFile) && file.size.positive? && file.size <= limit && types.include?(Marcel::MimeType.for(file.tempfile))
      raise Administration::Rejected.new('Choose a supported file within the upload limit', :unprocessable_entity)
    end
  end
end
