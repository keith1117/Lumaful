require "rails_helper"

RSpec.describe NotificationDeliveryJob, type: :job do
  let(:member) { User.create!(name: "UserA", email: "usera@example.test", phone_number: "+12125550101") }
  let(:host) { User.create!(name: "Host", email: "host@example.test") }
  let(:event) { Event.create!(title: "Campus Game Night", user: host, visibility: Event::PUBLIC_VISIBILITY) }
  let(:notification) do
    Notification.create!(user: member, event: event, notification_type: "event_update", body: "Campus Game Night moved to Room 310.")
  end

  before do
    EventRsvp.create!(user: member, event: event, status: 0, admission_state: "confirmed")
    NotificationPreference.create!(user: member, channels: %w[ email sms ], sms_consent: true)
  end

  it "sends the saved message once, even when its delivery job is repeated" do
    delivery = notification.deliveries.create!(channel: "email")

    expect do
      described_class.perform_now(delivery.id)
      described_class.perform_now(delivery.id)
    end.to change(ActionMailer::Base.deliveries, :size).by(1)

    mail = ActionMailer::Base.deliveries.last
    expect(mail.to).to eq([ member.email ])
    expect(mail.body.decoded).to include(notification.body)
    expect(delivery.reload.status).to eq("sent")
  end

  it "checks the provider before resolving an uncertain SMS" do
    sid = "SM00000000000000000000000000000001"
    delivery = notification.deliveries.create!(channel: "sms", status: "unknown", provider_id: sid)
    messages = double("Twilio message", fetch: double(status: "sent"))
    client = double("Twilio client")
    allow(Rails.configuration.x.twilio).to receive(:client).and_return(client)
    expect(client).to receive(:messages).with(sid).once.and_return(messages)

    described_class.perform_now(delivery.id)

    expect(delivery.reload).to have_attributes(provider_id: sid, status: "sent")
  end
end
