require "rails_helper"

RSpec.describe "Event notification triggers", type: :request do
  include ActiveJob::TestHelper

  let(:password) { "CampusExample123!" }
  let(:member) { User.create!(name: "UserA", email: "usera@example.test", password: password) }
  let(:host) { User.create!(name: "Host", email: "host@example.test", password: password) }
  let(:event) do
    Event.create!(title: "Campus Game Night", user: host, visibility: Event::PUBLIC_VISIBILITY,
      starts_at: 1.week.from_now, location: "Room 204")
  end

  around do |example|
    previous_adapter = ActiveJob::Base.queue_adapter
    ActiveJob::Base.queue_adapter = :test
    example.run
  ensure
    ActiveJob::Base.queue_adapter = previous_adapter
  end

  def log_in(account)
    post user_session_path, params: { user: { email: account.email, password: password } }
    expect(response).to have_http_status(:redirect)
  end

  it "queues the first reminder 24 hours before a new event" do
    log_in(host)
    starts_at = 1.week.from_now.change(usec: 0)

    expect do
      post events_path, params: { event: { title: "Campus Game Night", user_id: host.id,
        visibility: Event::PUBLIC_VISIBILITY, starts_at: starts_at.iso8601, location: "Room 204" } }
      expect(response).to have_http_status(:redirect)
    end.to have_enqueued_job(EventReminderJob).with(kind_of(Integer), starts_at.utc.iso8601(6)).at(starts_at - 24.hours)
  end

  it "creates one confirmation for a newly confirmed RSVP" do
    log_in(member)

    perform_enqueued_jobs do
      2.times do
        put "/api/v1/events/#{event.id}/rsvp", params: { status: 0 }, as: :json
        expect(response).to have_http_status(:ok)
      end
    end

    notification = member.notifications.sole
    expect(notification).to have_attributes(event: event, notification_type: "registration_confirmation")
    expect(notification.body).to include(event.title, event.location)
  end

  it "confirms attendance when the member saves the existing RSVP form" do
    log_in(member)

    perform_enqueued_jobs do
      post event_rsvps_path, params: { event_rsvp: { event_id: event.id, user_id: member.id, status: 0 } }
      expect(response).to redirect_to(event_rsvp_path(member.event_rsvps.sole))
    end

    expect(member.event_rsvps.sole).to be_confirmed_attendance
    expect(member.notifications.sole).to have_attributes(event: event, notification_type: "registration_confirmation")
  end

  it "confirms the next attendee when the member removes a confirmed RSVP" do
    next_member = User.create!(name: "UserB", email: "userb@example.test", password: password)
    event.update!(capacity: 1)
    rsvp = member.event_rsvps.create!(event: event, status: 0, admission_state: "confirmed")
    waiting = next_member.event_rsvps.create!(event: event, status: 0, admission_state: "waitlisted")
    log_in(member)

    perform_enqueued_jobs do
      delete event_rsvp_path(rsvp)
      expect(response).to redirect_to(event_rsvps_path)
    end

    expect(waiting.reload).to be_confirmed_attendance
    expect(next_member.notifications.sole).to have_attributes(event: event, notification_type: "registration_confirmation")
  end

  it "keeps the saved event details for each update and skips a repeated save with no change" do
    EventRsvp.create!(user: member, event: event, status: 0, admission_state: "confirmed")
    log_in(host)

    [ "Room 310", "Room 410", "Room 410" ].each do |location|
      patch event_path(event), params: { event: { location: location } }
      expect(response).to have_http_status(:see_other)
    end
    perform_enqueued_jobs

    changes = member.notifications.where(notification_type: "event_update").order(:id)
    expect(changes.size).to eq(2)
    expect(changes.first.body).to include("Room 310")
    expect(changes.first.body).not_to include("Room 410")
    expect(changes.last.body).to include("Room 410")
  end

  it "uses the cancellation recipients even when their RSVP changes before delivery" do
    rsvp = EventRsvp.create!(user: member, event: event, status: 0, admission_state: "confirmed")
    log_in(host)

    patch event_path(event), params: { event: { status: "canceled" } }
    expect(event.reload).to be_canceled
    rsvp.update!(admission_state: "canceled")
    perform_enqueued_jobs

    expect(member.notifications.sole).to have_attributes(notification_type: "event_cancellation")
  end

  it "rejects an event update from another account without sending messages" do
    log_in(member)

    expect do
      patch event_path(event), params: { event: { location: "Unexpected location" } }
    end.not_to have_enqueued_job

    expect(response).to have_http_status(:forbidden)
    expect(event.reload.location).to eq("Room 204")
  end
end
