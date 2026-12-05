require "rails_helper"

RSpec.describe "Event reminders", type: :job do
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers

  let(:member) { User.create!(name: "UserA", email: "usera@example.test") }
  let(:late_member) { User.create!(name: "UserB", email: "userb@example.test") }
  let(:host) { User.create!(name: "Host", email: "host@example.test") }

  around do |example|
    previous_adapter = ActiveJob::Base.queue_adapter
    ActiveJob::Base.queue_adapter = :test
    example.run
  ensure
    ActiveJob::Base.queue_adapter = previous_adapter
  end

  it "includes attendance confirmed at the deadline and sends each channel once" do
    travel_to(Time.zone.local(2027, 4, 7, 18, 1)) do
      due_at = 1.minute.ago
      event = Event.create!(title: "Campus Game Night", user: host, visibility: Event::PUBLIC_VISIBILITY,
        starts_at: due_at + 24.hours, location: "Room 204")
      EventRsvp.create!(event: event, user: member, status: 0, admission_state: "confirmed", confirmed_at: due_at)
      EventRsvp.create!(event: event, user: late_member, status: 0, admission_state: "confirmed", confirmed_at: Time.current)
      NotificationPreference.create!(user: member, channels: %w[ in_app email ])

      expect do
        perform_enqueued_jobs do
          2.times { EventReminderJob.perform_now(event.id, event.starts_at.utc.iso8601(6)) }
        end
      end.to change(ActionMailer::Base.deliveries, :size).by(1)

      reminder = member.notifications.sole
      expect(reminder).to have_attributes(event: event, notification_type: "reminder", scheduled_start: event.starts_at)
      expect(reminder.deliveries.pluck(:channel, :status)).to contain_exactly([ "email", "sent" ], [ "in_app", "delivered" ])
      expect(late_member.notifications).to be_empty
    end
  end
end
