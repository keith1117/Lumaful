require "rails_helper"

RSpec.describe NotificationDeliveryJob, type: :job do
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers

  let(:member) { User.create!(name: "UserA", email: "usera@example.test", phone_number: "+12125550101") }
  let(:host) { User.create!(name: "Host", email: "host@example.test") }
  let(:event) { Event.create!(title: "Campus Game Night", user: host, visibility: Event::PUBLIC_VISIBILITY) }
  let(:notification) do
    Notification.create!(user: member, event: event, notification_type: "event_update", body: "Campus Game Night moved to Room 310.")
  end

  around do |example|
    previous_adapter = ActiveJob::Base.queue_adapter
    ActiveJob::Base.queue_adapter = :test
    example.run
  ensure
    ActiveJob::Base.queue_adapter = previous_adapter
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

  it "keeps an interrupted SMS pending without scheduling another send" do
    delivery = notification.deliveries.create!(channel: "sms")
    allow(TwilioMessaging).to receive(:client).and_return(double("Twilio client"))
    allow(TwilioMessaging).to receive(:submit).and_raise(Timeout::Error)

    expect do
      described_class.perform_now(delivery.id)
    end.not_to have_enqueued_job(described_class)

    expect(delivery.reload).to have_attributes(status: "unknown", retryable: false)
  end

  context "when Twilio rate limits SMS" do
    let(:sms) { notification.deliveries.create!(channel: "sms") }
    let(:now) { Time.zone.local(2027, 4, 7, 18) }
    let(:rate_limit_error) { Twilio::REST::RestError.new("Too many requests", Twilio::Response.new(429, "{}")) }

    before do
      allow(TwilioMessaging).to receive(:client).and_return(double("Twilio client"))
      allow(TwilioMessaging).to receive(:submit).and_raise(rate_limit_error)
    end

    it "queues a delayed retry of the same SMS and leaves the sent email alone" do
      email = notification.deliveries.create!(channel: "email", status: "sent")
      sid = "SM00000000000000000000000000000002"

      travel_to(now) do
        expect do
          described_class.perform_now(sms.id)
        end.to have_enqueued_job(described_class).with(sms.id).at(now + 30.seconds).once

        expect(sms.reload).to have_attributes(status: "failed", retryable: true)
        described_class.perform_now(sms.id)
        expect(TwilioMessaging).to have_received(:submit).once
      end

      travel_to(now + 30.seconds) do
        allow(TwilioMessaging).to receive(:submit).and_return(double(sid: sid, status: "sent"))
        expect do
          perform_enqueued_jobs(only: described_class, at: Time.current)
        end.not_to change(ActionMailer::Base.deliveries, :size)
      end

      expect(sms.reload).to have_attributes(provider_id: sid, status: "sent")
      expect(email.reload.status).to eq("sent")
      expect(notification.deliveries.ids).to match_array([ sms.id, email.id ])
    end

    it "increases the delay and stops after two retries" do
      travel_to(now) { described_class.perform_now(sms.id) }

      travel_to(now + 30.seconds) do
        expect do
          perform_enqueued_jobs(only: described_class, at: Time.current)
        end.to have_enqueued_job(described_class).with(sms.id).at(now + 90.seconds).once
      end

      travel_to(now + 90.seconds) do
        expect do
          perform_enqueued_jobs(only: described_class, at: Time.current)
        end.not_to have_enqueued_job(described_class)
      end

      expect(TwilioMessaging).to have_received(:submit).exactly(3).times
      expect(sms.reload).to have_attributes(status: "failed", retryable: false)
    end
  end
end
