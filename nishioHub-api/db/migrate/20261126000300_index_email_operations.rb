class IndexEmailOperations < ActiveRecord::Migration[8.1]
  def change
    add_index :email_deliveries,[:recipient_email,:status]
    add_index :email_deliveries,:created_at
  end
end
