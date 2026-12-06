class AddPayoutArrangements < ActiveRecord::Migration[8.1]
  def change
    add_column :billing_requests,:details,:jsonb,null:false,default:{}
    create_table :billing_payout_methods do |t|
      t.references :user,null:false,foreign_key:true
      t.string :label,null:false
      t.text :encrypted_details,null:false
      t.references :verified_by,foreign_key:{to_table: :users}
      t.datetime :verified_at
      t.timestamps
    end
  end
end
