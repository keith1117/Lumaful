require "rails_helper"

RSpec.describe "Saving events", type: :request do
  let(:password) { "CampusExample123!" }
  let(:member) { User.create!(name: "UserA", email: "usera@example.test", password: password) }
  let(:event) do
    host = User.create!(name: "Event Host", email: "host@example.test")
    Event.create!(
      user: host,
      title: "Campus Game Night",
      starts_at: 1.week.from_now,
      location: "Room 204",
      visibility: Event.defined_enums.fetch("visibility", {}).fetch("public", 0)
    )
  end
  let(:save_path) { "/events/#{event.id}/saved_event" }

  it "creates a saved event for the member who is signed in" do
    post "/users/sign_in", params: { user: { email: member.email, password: password } }
    expect(response).to have_http_status(:redirect)

    expect { post save_path }.to change { SavedEvent.where(user: member, event: event).count }.by(1)
    expect(response).to redirect_to(event_path(event))
    follow_redirect!
    expect(response.body).to include("Event saved.")

    get "/saved_events"
    expect(response).to have_http_status(:ok)
    expect(response.body).to include(event.title)
  end

  it "redirects a visitor to sign in without saving the event" do
    expect { post save_path }.not_to change(SavedEvent, :count)
    expect(response).to redirect_to("/users/sign_in")
    follow_redirect!
    expect(response).to have_http_status(:ok)
    expect(response.body).to include('name="user[email]"')
  end
end
