class TrackEmailWebhookProcessing < ActiveRecord::Migration[8.1]
  def change
    add_reference :email_webhook_events,:email_delivery,foreign_key:{on_delete: :nullify}
    add_column :email_webhook_events,:event_type,:string
    add_column :email_webhook_events,:provider_message_id,:string
    add_column :email_webhook_events,:occurred_at,:datetime
    add_column :email_webhook_events,:processed_at,:datetime
    add_index :email_webhook_events,[:processed_at,:created_at]
  end
end
