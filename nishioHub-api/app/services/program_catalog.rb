# Stable stage keys are stored on programs; labels are shared by every API client.
module ProgramCatalog
  STAGES = {
    'primary' => 'Primary School', 'secondary' => 'Secondary School',
    'university' => 'University & College', 'career' => 'Early Career',
    'professionals' => 'Professionals & Leaders'
  }.freeze
  THEMES = {
    'career_guidance' => 'Career Guidance', 'academic_support' => 'Academic Support',
    'digital_skills' => 'Digital & Tech Skills', 'entrepreneurship' => 'Entrepreneurship',
    'leadership' => 'Leadership & Life Skills', 'wellbeing' => 'Wellbeing & Mindset',
    'industry_exposure' => 'Industry Exposure', 'innovation' => 'Innovation & Projects'
  }.freeze
  DEFAULT_CATEGORIES = ['Data & AI', 'Technology', 'Agribusiness', 'Leadership', 'Business',
    'Academic Learning', 'Career Development', 'Wellbeing & Life Skills'].freeze

  def self.choices
    { stages: STAGES.map { |key, name| { key: key, name: name } },
      themes: THEMES.map { |key, name| { key: key, name: name } } }
  end

  def self.as_json
    choices.merge(
      categories: Category.active.ordered.map { |category| { id: category.id, name: category.name, slug: category.slug } } )
  end

  # Re-running seeds must preserve staff edits, inactive categories and assignments.
  def self.seed_missing!
    DEFAULT_CATEGORIES.each do |name|
      next if Category.where('LOWER(name) = ?', name.downcase).exists? || Category.exists?(slug: name.parameterize)
      Category.create!(name: name, position: Category.maximum(:position).to_i + 1)
    end
  end
end
