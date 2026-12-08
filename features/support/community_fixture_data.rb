module CommunityFixtureData
  class School < ApplicationRecord
    self.table_name = "schools"
  end

  class Community < ApplicationRecord
    self.table_name = "communities"
  end

  class CommunityMembership < ApplicationRecord
    self.table_name = "community_memberships"
    belongs_to :user
  end

  class SavedEvent < ApplicationRecord
    self.table_name = "saved_events"
    belongs_to :user
    belongs_to :event
  end

  class SchoolVerificationRequest < ApplicationRecord
    self.table_name = "school_verification_requests"
    belongs_to :user
  end

  class Subscription < ApplicationRecord
    self.table_name = "subscriptions"
    belongs_to :user
  end

  class NotificationPreference < ApplicationRecord
    self.table_name = "notification_preferences"
    belongs_to :user
  end

  class Notification < ApplicationRecord
    self.table_name = "notifications"
    belongs_to :user
    belongs_to :event
  end

  class NotificationDelivery < ApplicationRecord
    self.table_name = "notification_deliveries"
    belongs_to :notification, class_name: "CommunityFixtureData::Notification"
  end

  TABLES = {
    "School" => { name: :string },
    "Community" => { name: :string, school_id: :bigint },
    "CommunityMembership" => { user_id: :bigint, community_id: :bigint, status: :string },
    "SavedEvent" => { user_id: :bigint, event_id: :bigint },
    "SchoolVerificationRequest" => {
      user_id: :bigint, email: :string, expires_at: :datetime, used_at: :datetime, replaced_at: :datetime
    },
    "Subscription" => { user_id: :bigint, plan: :string, status: :string },
    "NotificationPreference" => {
      user_id: :bigint, channels: :jsonb, reminders_enabled: :boolean, sms_consent: :boolean
    },
    "Notification" => {
      user_id: :bigint, event_id: :bigint, notification_type: :string, body: :text, read_at: :datetime
    },
    "NotificationDelivery" => {
      notification_id: :bigint, channel: :string, status: :string, provider_id: :string, retryable: :boolean
    }
  }.freeze

  def self.model(name)
    name.safe_constantize || const_get(name, false)
  end

  # The extra columns and input rows live in the scenario's test transaction.
  def self.with_schema
    changed_models = []
    raise "BDD fixtures require the Rails test environment." unless Rails.env.test?

    ApplicationRecord.with_connection do |connection|
      connection.transaction(requires_new: true) do
        {
          User => {
            verified_school_id: :bigint, verified_school_email: :string,
            school_verified_at: :datetime, phone_number: :string, role: [ :string, { default: "user" } ]
          },
          Event => {
            community_id: :bigint, description: :text, capacity: :integer, ends_at: :datetime,
            status: [ :string, { default: "published" } ], approval_required: [ :boolean, { default: false } ]
          },
          EventRsvp => { admission_state: :string }
        }.each do |record, fields|
          missing_fields = fields.reject { |field, _| connection.column_exists?(record.table_name, field) }
          next if missing_fields.empty?

          changed_models << record
          missing_fields.each do |field, definition|
            type, options = Array(definition)
            connection.add_column(record.table_name, field, type, **(options || {}))
          end
          record.reset_column_information
        end

        TABLES.each do |name, fields|
          record = model(name)
          next if connection.table_exists?(record.table_name)

          changed_models << record
          connection.create_table(record.table_name) do |table|
            fields.each { |field, type| table.column(field, type) }
            table.timestamps
          end
          record.reset_column_information
        end

        yield
        raise ActiveRecord::Rollback
      end
    ensure
      # Reset the models before returning the connection that used the temporary schema.
      connection.clear_cache! if changed_models.any?
      changed_models.each(&:reset_column_information)
    end
  end
end
