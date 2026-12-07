class CreateNotificationPreferences < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :phone_number, :string

    create_table :notification_preferences do |t|
      t.references :user, null: false, foreign_key: true, index: { unique: true }
      t.jsonb :channels, default: [ "in_app" ], null: false
      t.boolean :reminders_enabled, default: true, null: false
      t.boolean :sms_consent, default: false, null: false
      t.string :email_address
      t.string :phone_number
      t.timestamps
    end
  end
end
