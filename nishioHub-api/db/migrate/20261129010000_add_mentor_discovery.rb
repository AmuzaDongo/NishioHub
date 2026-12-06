class AddMentorDiscovery < ActiveRecord::Migration[8.1]
  def change
    add_column :mentor_profiles, :industry, :string, limit: 100
    add_column :mentor_profiles, :mentorship_formats, :jsonb, default: ['online'], null: false
    create_table :mentor_bookmarks do |t|
      t.references :user, null: false, foreign_key: true
      t.references :mentor, null: false, foreign_key: {to_table: :users}
      t.timestamps
    end
    add_index :mentor_bookmarks, [:user_id, :mentor_id], unique: true
  end
end
