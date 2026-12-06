class CreateContactManagement < ActiveRecord::Migration[8.1]
  def change
    add_column :public_inquiries,:workflow_status,:string,null:false,default:'open'
    add_column :public_inquiries,:priority,:string,null:false,default:'medium'
    add_reference :public_inquiries,:assignee,foreign_key:{to_table: :users,on_delete: :nullify}
    add_column :public_inquiries,:resolved_at,:datetime
    add_column :public_inquiries,:safeguarding_flag,:boolean,null:false,default:false
    add_column :public_inquiries,:safeguarding_reviewed,:boolean,null:false,default:false
    add_index :public_inquiries,[:workflow_status,:priority,:created_at],name:'index_inquiries_contact_workflow'
    reversible do |direction|
      direction.up { execute "UPDATE public_inquiries SET workflow_status = 'resolved', resolved_at = updated_at WHERE reviewed = TRUE" }
    end
    create_table :inquiry_entries do |t|
      t.references :public_inquiry,null:false,foreign_key:true
      t.references :author,foreign_key:{to_table: :users,on_delete: :nullify}
      t.string :kind,null:false
      t.text :body,null:false
      t.string :client_nonce,null:false
      t.timestamps
    end
    add_index :inquiry_entries,[:public_inquiry_id,:client_nonce],unique:true
  end
end
