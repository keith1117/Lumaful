class AddSmsRetryTrackingToNotificationDeliveries < ActiveRecord::Migration[8.1]
  def change
    add_column :notification_deliveries, :sms_retry_count, :integer, default: 0, null: false
    add_column :notification_deliveries, :retry_at, :datetime
  end
end
