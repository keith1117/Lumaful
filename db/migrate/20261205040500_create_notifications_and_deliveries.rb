class CreateNotificationsAndDeliveries < ActiveRecord::Migration[8.1]
  def change
    create_table :notifications do |t|
      t.references :user, null: false, foreign_key: true
      t.references :event, foreign_key: { on_delete: :nullify }
      t.string :notification_type, null: false
      t.text :body, null: false
      t.string :source_key
      t.datetime :scheduled_start
      t.datetime :read_at
      t.timestamps
      t.index [ :user_id, :event_id, :notification_type, :source_key ], unique: true, name: "index_notifications_on_recipient_and_trigger"
    end

    create_table :notification_deliveries do |t|
      t.references :notification, null: false, foreign_key: true, index: false
      t.string :channel, null: false
      t.string :status, default: "queued", null: false
      t.string :provider_id
      t.boolean :retryable, default: false, null: false
      t.timestamps
      t.index [ :notification_id, :channel ], unique: true
      t.index :provider_id, unique: true, where: "provider_id IS NOT NULL"
    end
  end
end
