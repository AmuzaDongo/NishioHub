class AddMentorManagementStatus < ActiveRecord::Migration[8.1]
  def change
    add_column :mentor_profiles, :management_status, :string, null: false, default: 'active'
    add_check_constraint :mentor_profiles, "management_status IN ('active', 'inactive', 'suspended')", name: 'mentor_management_status_valid'
  end
end
