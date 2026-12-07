require "rails_helper"

RSpec.describe NotificationDelivery, type: :model do
  let(:member) { User.create!(name: "UserA", email: "usera@example.test") }
  let(:notification) { member.notifications.create!(notification_type: "event_update", body: "Room 310") }
  subject(:delivery) { described_class.new(notification: notification, channel: "sms") }

  it { is_expected.to belong_to(:notification) }
  it { is_expected.to validate_inclusion_of(:channel).in_array(%w[ in_app email sms ]) }
  it { is_expected.to validate_inclusion_of(:status).in_array(%w[ queued sending submitted sent delivered failed unknown skipped ]) }

  it "keeps only one delivery per channel for a notification" do
    delivery.save!

    expect do
      notification.deliveries.create!(channel: "sms")
    end.to raise_error(ActiveRecord::RecordNotUnique)
  end
end
