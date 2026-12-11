class Api::V1::CategoriesController < ApplicationController
  before_action :authenticate_user!, only: %i[workspace create update destroy upload_image destroy_image]
  before_action :require_admin!, only: %i[workspace create update destroy upload_image destroy_image]
  before_action :set_category, only: %i[show update destroy upload_image destroy_image]

  def workspace
    response.headers['Cache-Control'] = 'private, no-store'
    status = params[:status].presence || 'all'
    sort = params[:sort].presence || 'position'
    direction = params[:direction].presence || 'asc'
    page = params.fetch(:page, '1').to_s
    per_page = params.fetch(:per_page, '10').to_s
    unless %w[all active inactive].include?(status) && %w[name position updated_at].include?(sort) &&
        %w[asc desc].include?(direction) && page.match?(/\A[1-9]\d{0,5}\z/) && %w[10 25 50].include?(per_page)
      return render_error('Choose valid category filters and pagination', :unprocessable_entity)
    end
    scope = Category.all
    if params[:q].present?
      term = "%#{ActiveRecord::Base.sanitize_sql_like(params[:q].to_s.strip.first(150))}%"
      scope = scope.where('name ILIKE :term OR slug ILIKE :term OR description ILIKE :term', term: term)
    end
    scope = scope.where(is_active: status == 'active') unless status == 'all'
    total = scope.count
    page_number = page.to_i
    per = per_page.to_i
    rows = scope.includes(:services, image_attachment: :blob).order(sort => direction, id: :asc).limit(per).offset((page_number - 1) * per).to_a
    program_counts = PlatformProgram.where(category_id: rows.map(&:id)).group(:category_id).count
    render json: {
      items: rows.map { |category| CategorySerializer.new(category, program_count: program_counts.fetch(category.id, 0)).as_json },
      meta: { page: page_number, per_page: per, total: total, total_pages: (total / per.to_f).ceil },
      stats: { total: Category.count, active: Category.active.count, inactive: Category.where(is_active: false).count,
        assigned: Category.where(id: PlatformProgram.where.not(category_id: nil).select(:category_id)).count }
    }
  end

  def index
    scope = Category.includes(:services, image_attachment: :blob)

    scope = scope.where(is_active: true) unless include_inactive?

    if params[:parent_id].present?
      scope = if params[:parent_id] == "null"
                scope.where(parent_id: nil)
              else
                scope.where(parent_id: params[:parent_id])
              end
    end

    if params[:q].present?
      scope = scope.where(
        "categories.name ILIKE :q OR categories.description ILIKE :q",
        q: "%#{params[:q]}%"
      )
    end

    scope = case params[:sort]
            when "name" then scope.order(:name)
            when "newest" then scope.order(created_at: :desc)
            else scope.ordered
            end

    skip = [params.fetch(:skip, 0).to_i, 0].max
    limit = [[params.fetch(:limit, 100).to_i, 1].max, 100].min
    categories = scope.offset(skip).limit(limit).to_a
    program_counts = PlatformProgram.where(category_id: categories.map(&:id)).group(:category_id).count
    render json: categories.map { |category| CategorySerializer.new(category, program_count: program_counts.fetch(category.id, 0)).as_json }, status: :ok
  end

  def show
    return render_error("Category not found", :not_found) if !@category.is_active && !admin?

    render json: CategorySerializer.new(@category).as_json, status: :ok
  end

  def show_by_slug
    category = Category.includes(:services, image_attachment: :blob).find_by(slug: params[:slug])
    return render_error("Category not found", :not_found) if category.nil?
    return render_error("Category not found", :not_found) if !category.is_active && !admin?

    render json: CategorySerializer.new(category).as_json, status: :ok
  end

  def create
    save_category(Category.new, :created)
  end

  def update
    save_category(@category, :ok)
  end

  def destroy
    if @category.services.exists?
      count = @category.services.count
      return render_error("Category is in use by #{count} service(s)", :unprocessable_entity)
    end

    if @category.platform_programs.exists?
      return render_error('Category is in use by programs. Reassign the programs or deactivate the category.', :unprocessable_entity)
    end
    @category.image.purge if @category.image.attached?
    @category.destroy!
    render json: { detail: "Category deleted" }, status: :ok
  end

  def upload_image
    file = params[:image]

    return render_error("Image is required", :unprocessable_entity) if file.blank?

    unless file.respond_to?(:content_type) && Category::IMAGE_CONTENT_TYPES.include?(file.content_type)
      return render_error("Image must be a PNG, JPEG, or WebP image", :unprocessable_entity)
    end

    if file.size > Category::IMAGE_MAX_SIZE
      return render_error("Image must be smaller than 5 MB", :unprocessable_entity)
    end

    @category.image.purge if @category.image.attached?
    @category.image.attach(file)

    render json: CategorySerializer.new(@category.reload).as_json, status: :ok
  end

  def destroy_image
    @category.image.purge if @category.image.attached?
    head :no_content
  end

  private

  def save_category(category, status)
    attributes = category_params.to_h
    removal = attributes.delete('remove_image')
    unless removal.nil? || [true, false, 'true', 'false'].include?(removal)
      return render_error('Choose whether to remove the image', :unprocessable_entity)
    end
    if [true, 'true'].include?(removal) && attributes['image'].present?
      return render_error('Choose a replacement image or remove it, not both', :unprocessable_entity)
    end
    attributes['topics'] = attributes['topics'].reject(&:blank?) if attributes['topics'].is_a?(Array)
    category.assign_attributes(attributes)
    category.image = nil if [true, 'true'].include?(removal)
    if category.save
      render json: CategorySerializer.new(category).as_json, status: status
    else
      render_error(category.errors.full_messages, :unprocessable_entity)
    end
  end

  def set_category
    @category = Category.includes(:services, image_attachment: :blob).find_by(id: params[:id]) ||
                Category.includes(:services, image_attachment: :blob).find_by(slug: params[:id])
    return if @category

    render_error("Category not found", :not_found)
  end

  def category_params
    source = params[:category].present? ? params.require(:category) : params
    source.permit(
      :name, :slug, :description, :position, :is_active, :parent_id, :image_alt, :image, :remove_image,
      topics: []
    )
  end

  def include_inactive?
    params[:include_inactive] == "true" && admin?
  end

  def admin?
    current_user&.platform_admin?
  end
end
