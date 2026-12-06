class CreateEmailCommunications < ActiveRecord::Migration[8.1]
  def change
    create_table :email_deliveries do |t|
      t.references :user, foreign_key: {on_delete: :nullify}
      t.string :recipient_email, null:false
      t.string :sender_email, null:false
      t.string :sender_name, null:false
      t.string :subject, null:false
      t.string :category, null:false
      t.string :event, null:false
      t.string :source_type
      t.bigint :source_id
      t.string :idempotency_key, null:false
      t.string :status, null:false, default:'pending'
      t.integer :attempts, null:false, default:0
      t.string :provider, null:false, default:'mailtrap'
      t.string :provider_message_id
      t.string :error_message
      t.datetime :queued_at
      t.datetime :sent_at
      t.datetime :delivered_at
      t.datetime :failed_at
      t.datetime :last_event_at
      t.timestamps
    end
    add_index :email_deliveries,:idempotency_key,unique:true
    add_index :email_deliveries,:provider_message_id
    add_index :email_deliveries,[:status,:created_at]
    create_table :email_preferences do |t|
      t.references :user,null:false,foreign_key:true,index:{unique:true}
      t.jsonb :topics,null:false,default:{}
      t.datetime :consented_at
      t.timestamps
    end
    create_table :email_request_limits do |t|
      t.string :digest,null:false
      t.datetime :created_at,null:false
    end
    add_index :email_request_limits,[:digest,:created_at]
    create_table :email_webhook_events do |t|
      t.string :event_id,null:false
      t.datetime :created_at,null:false
    end
    add_index :email_webhook_events,:event_id,unique:true
  end
end
