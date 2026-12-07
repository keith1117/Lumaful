require "rails_helper"

RSpec.describe "Notification history", type: :request do
  let(:password) { "CampusExample123!" }
  let(:member) { User.create!(name: "UserA", email: "usera@example.test", password: password) }
  let(:other) { User.create!(name: "UserB", email: "userb@example.test") }
  let(:event) { Event.create!(title: "Campus Game Night", user: other, visibility: Event::PUBLIC_VISIBILITY) }

  def log_in
    post user_session_path, params: { user: { email: member.email, password: password } }
    expect(response).to have_http_status(:redirect)
  end

  it "requires a session for JSON notification history" do
    get "/api/v1/me/notifications"

    expect(response).to have_http_status(:unauthorized)
  end

  it "shows only the member's messages in order and keeps the original read time" do
    older = Notification.create!(user: member, event: event, notification_type: "event_update",
      body: "Earlier update", created_at: 1.day.ago)
    newer = Notification.create!(user: member, event: event, notification_type: "event_cancellation", body: "Canceled")
    other_notice = Notification.create!(user: other, event: event, notification_type: "event_update", body: "Other account")
    log_in

    get "/api/v1/me/notifications"
    expect(response.parsed_body.map { |record| record.fetch("id") }).to eq([ newer.id, older.id ])

    patch "/api/v1/me/notifications/#{other_notice.id}", params: { read: true }, as: :json
    expect(response).to have_http_status(:forbidden)
    expect(other_notice.reload.read_at).to be_nil

    patch "/api/v1/me/notifications/#{newer.id}", params: { read: true }, as: :json
    expect(response).to have_http_status(:ok)
    original_read_time = newer.reload.read_at
    expect(original_read_time).to be_present
    patch "/api/v1/me/notifications/#{newer.id}", params: { read: true }, as: :json
    expect(newer.reload.read_at).to eq(original_read_time)
    expect(older.reload.read_at).to be_nil
  end

  it "redacts restricted details in JSON while allowing the owner to mark the notice read" do
    event.update!(visibility: Event::SCHOOL_VISIBILITY, location: "Private Room")
    notice = Notification.create!(user: member, event: event, notification_type: "event_update",
      body: "Private event change")
    log_in

    get "/api/v1/me/notifications/#{notice.id}"
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch("body")).to include("unavailable")
    expect(response.body).not_to include(event.title, event.location, notice.body, event_path(event))

    patch "/api/v1/me/notifications/#{notice.id}", params: { read: true }, as: :json
    expect(response).to have_http_status(:ok)
    expect(notice.reload.read_at).to be_present
  end
end
