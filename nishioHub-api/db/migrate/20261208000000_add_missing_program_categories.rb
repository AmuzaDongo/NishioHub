class AddMissingProgramCategories < ActiveRecord::Migration[8.1]
  def up
    # Insert only; existing categories (including inactive ones) remain unchanged.
    names = ['Data & AI', 'Technology', 'Agribusiness', 'Leadership', 'Business',
      'Academic Learning', 'Career Development', 'Wellbeing & Life Skills']
    names.each do |name|
      quoted_name = connection.quote(name)
      quoted_slug = connection.quote(name.parameterize)
      execute <<~SQL
        INSERT INTO categories (name, slug, position, is_active, created_at, updated_at)
        SELECT #{quoted_name}, #{quoted_slug}, COALESCE(MAX(position), 0) + 1, TRUE, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP
        FROM categories
        HAVING NOT EXISTS (SELECT 1 FROM categories WHERE LOWER(name) = LOWER(#{quoted_name}) OR slug = #{quoted_slug})
      SQL
    end
  end

  def down
    # These are shared business records and may already be assigned to programs.
  end
end
