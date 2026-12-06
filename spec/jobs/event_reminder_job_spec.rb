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

  it "skips a reminder job once its send window has closed" do
    due_at = Time.zone.local(2027, 4, 7, 18)
    event = Event.create!(title: "Campus Game Night", user: host, visibility: Event::PUBLIC_VISIBILITY,
      starts_at: due_at + 24.hours)
    EventRsvp.create!(event: event, user: member, status: 0, admission_state: "confirmed", confirmed_at: due_at)

    travel_to(due_at + 5.minutes) do
      expect do
        EventReminderJob.perform_now(event.id, event.starts_at.utc.iso8601(6))
      end.not_to have_enqueued_job(EventNotificationJob)
    end
  end

  it "skips an already queued reminder when delivery waits past the window" do
    due_at = Time.zone.local(2027, 4, 7, 18)
    delivery = travel_to(due_at) do
      event = Event.create!(title: "Campus Game Night", user: host, visibility: Event::PUBLIC_VISIBILITY,
        starts_at: due_at + 24.hours)
      EventRsvp.create!(event: event, user: member, status: 0, admission_state: "confirmed", confirmed_at: due_at)
      NotificationPreference.create!(user: member, channels: [ "email" ])
      reminder = member.notifications.create!(event: event, notification_type: "reminder", body: "Campus Game Night starts tomorrow.")
      reminder.deliveries.create!(channel: "email")
    end

    travel_to(due_at + 6.minutes) do
      expect do
        NotificationDeliveryJob.perform_now(delivery.id)
      end.not_to change(ActionMailer::Base.deliveries, :size)

      expect(delivery.reload.status).to eq("skipped")
    end
  end
end
