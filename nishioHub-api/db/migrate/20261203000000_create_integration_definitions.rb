class CreateIntegrationDefinitions < ActiveRecord::Migration[8.1]
  def change
    create_table :integration_definitions do |t|
      t.string :provider_key, null: false
      t.string :name, null: false
      t.string :category, null: false
      t.string :label, null: false
      t.text :description, null: false
      t.string :docs_url
      t.jsonb :fields, null: false, default: []
      t.references :updated_by, foreign_key: {to_table: :users}
      t.integer :lock_version, null: false, default: 0
      t.timestamps
    end
    add_index :integration_definitions, :provider_key, unique: true
  end
end
