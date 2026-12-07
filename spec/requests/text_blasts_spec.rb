require "rails_helper"

RSpec.describe "Event text blasts", type: :request do
  include ActiveJob::TestHelper

  let(:password) { "CampusExample123!" }
  let(:host) { User.create!(name: "Morgan Host", email: "morgan@example.test", password: password) }
  let(:attendee) do
    User.create!(name: "Avery Attendee", email: "avery@example.test", password: password, phone_number: "+12125550101")
  end
  let(:event) { host.events.create!(title: "Club Showcase", visibility: Event::PUBLIC_VISIBILITY) }

  around do |example|
    previous_adapter = ActiveJob::Base.queue_adapter
    ActiveJob::Base.queue_adapter = :test
    example.run
  ensure
    ActiveJob::Base.queue_adapter = previous_adapter
  end

  before do
    event.event_rsvps.create!(user: attendee, status: EventRsvp::GOING, admission_state: "confirmed")
    attendee.create_notification_preference!(channels: [ "sms" ], sms_consent: true)
  end

  it "queues a text for an eligible recipient when the event host submits it" do
    log_in(host)

    expect do
      post event_text_blast_path(event), params: { text_blast: { message: "Meet at the entrance." } }
    end.to have_enqueued_job(TextBlastDeliveryJob).with(event.id, attendee.id, "Meet at the entrance.").once
    expect(response).to redirect_to(event_path(event, anchor: "event-text-blast"))
  end

  it "rejects a text submission by an attendee and queues nothing" do
    log_in(attendee)

    expect do
      post event_text_blast_path(event), params: { text_blast: { message: "Meet at the entrance." } }
    end.not_to have_enqueued_job
    expect(response).to have_http_status(:forbidden)
  end

  it "rejects a blank message and queues nothing" do
    log_in(host)

    expect do
      post event_text_blast_path(event), params: { text_blast: { message: "   " } }
    end.not_to have_enqueued_job

    follow_redirect!
    alert = Nokogiri::HTML(response.body).at_css('[role="alert"]')
    expect(alert.text).to eq("Text message can't be blank.")
  end

  def log_in(user)
    post user_session_path, params: { user: { email: user.email, password: password } }
    expect(response).to have_http_status(:redirect)
  end
end
