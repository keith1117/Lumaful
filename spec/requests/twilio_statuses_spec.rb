require "rails_helper"

RSpec.describe "Twilio SMS status callbacks", type: :request do
  let(:auth_token) { "test-only-token" }
  let(:callback_url) { "http://www.example.com/webhooks/twilio/status?source=notifications" }
  let(:sid) { "SM00000000000000000000000000000001" }
  let(:member) { User.create!(name: "UserA", email: "usera@example.test", phone_number: "+12125550101") }
  let(:host) { User.create!(name: "Host", email: "host@example.test") }
  let(:event) { Event.create!(title: "Campus Game Night", user: host, visibility: Event::PUBLIC_VISIBILITY) }
  let(:notification) { member.notifications.create!(event: event, notification_type: "event_update", body: "Moved to Room 310") }
  let(:delivery) { notification.deliveries.create!(channel: "sms") }
  let(:messages) { double("Twilio messages") }

  before do
    member.event_rsvps.create!(event: event, status: 0, admission_state: "confirmed")
    member.create_notification_preference!(channels: [ "sms" ], sms_consent: true)

    options = Rails.configuration.x.twilio
    allow(options).to receive(:client).and_return(double("Twilio client", messages: messages))
    allow(options).to receive(:from_number).and_return("+12125550102")
    allow(options).to receive(:auth_token).and_return(auth_token)
    allow(options).to receive(:status_callback_url).and_return(callback_url)
  end

  def report_status(url, status)
    params = { "MessageSid" => sid, "MessageStatus" => status }
    validator = Twilio::Security::RequestValidator.new(auth_token)
    post url, params: params, headers: { "X-Twilio-Signature" => validator.build_signature_for(url, params) }
    expect(response).to have_http_status(:no_content)
  end

  it "records a delivery callback after the send response times out" do
    sent_callback_url = nil
    expect(messages).to receive(:create).once do |**fields|
      sent_callback_url = fields.fetch(:status_callback)
      raise Timeout::Error
    end

    NotificationDeliveryJob.perform_now(delivery.id)
    expect(delivery.reload).to have_attributes(status: "unknown", provider_id: nil)
    expect(URI.decode_www_form(URI(sent_callback_url).query)).to include([ "source", "notifications" ])

    report_status(sent_callback_url, "delivered")
    NotificationDeliveryJob.perform_now(delivery.id)

    expect(delivery.reload).to have_attributes(status: "delivered", provider_id: sid)
  end

  it "keeps a delivered status reported before the send response returns" do
    allow(messages).to receive(:create) do |**fields|
      report_status(fields.fetch(:status_callback), "delivered")
      double(sid: sid, status: "queued")
    end

    NotificationDeliveryJob.perform_now(delivery.id)

    expect(delivery.reload).to have_attributes(status: "delivered", provider_id: sid)
  end
end
