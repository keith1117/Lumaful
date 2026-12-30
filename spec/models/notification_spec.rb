require "rails_helper"

RSpec.describe Notification, type: :model do
  let(:member) { User.create!(name: "UserA", email: "usera@example.test") }
  let(:host) { User.create!(name: "Host", email: "host@example.test") }
  let(:event) { Event.create!(title: "Campus Game Night", user: host, starts_at: 1.week.from_now) }
  subject(:notification) { described_class.new(user: member, event: event, notification_type: "event_update", body: "Room 310") }

  it { is_expected.to belong_to(:user) }
  it { is_expected.to belong_to(:event).optional }
  it { is_expected.to have_many(:deliveries).dependent(:destroy) }
  it { is_expected.to validate_presence_of(:body) }
  it { is_expected.to validate_inclusion_of(:notification_type).in_array(%w[ registration_confirmation event_update event_cancellation reminder ]) }

  it "uses the scheduled start to identify repeated reminders for the same attendee" do
    notification.update!(notification_type: "reminder")

    expect(notification).to have_attributes(scheduled_start: event.starts_at, source_key: event.starts_at.utc.iso8601(6))
    expect do
      described_class.create!(user: member, event: event, notification_type: "reminder", body: "Same schedule")
    end.to raise_error(ActiveRecord::RecordNotUnique)
  end
end
