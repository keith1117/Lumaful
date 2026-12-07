require "rails_helper"

RSpec.describe "Event ownership", type: :request do
  include Devise::Test::IntegrationHelpers

  let(:host) { User.create!(name: "Host", email: "host@example.test") }
  let(:attendee) { User.create!(name: "Attendee", email: "attendee@example.test") }
  let(:event) do
    host.events.create!(title: "Campus Game Night", location: "Room 204",
      visibility: Event::PUBLIC_VISIBILITY)
  end
  let(:event_details) do
    { title: "Campus Meetup", location: "Room 204", starts_at: 1.week.from_now.iso8601,
      visibility: Event::PUBLIC_VISIBILITY }
  end

  it "requires visitors to sign in before creating an event" do
    get new_event_path
    expect(response).to redirect_to(new_user_session_path)

    expect do
      post events_path, params: { event: event_details }
    end.not_to change(Event, :count)
    expect(response).to redirect_to(new_user_session_path)
  end

  it "requires visitors to sign in before managing an event" do
    get edit_event_path(event)
    expect(response).to redirect_to(new_user_session_path)

    patch event_path(event), params: { event: { location: "Room 310" } }
    expect(response).to redirect_to(new_user_session_path)

    delete event_path(event)
    expect(response).to redirect_to(new_user_session_path)
    expect(event.reload.location).to eq("Room 204")
  end

  it "creates the event for the signed in host when a different user ID is submitted" do
    sign_in host

    expect do
      post events_path, params: { event: event_details.merge(user_id: attendee.id) }
    end.to change(Event, :count).by(1)

    created_event = Event.find_by!(title: "Campus Meetup")
    expect(response).to redirect_to(event_path(created_event))
    expect(created_event.user_id).to eq(host.id)
  end

  it "allows the host to edit the event and keeps its owner when a different user ID is submitted" do
    sign_in host

    get edit_event_path(event)
    expect(response).to have_http_status(:ok)

    patch event_path(event), params: { event: { location: "Room 310", user_id: attendee.id } }
    expect(response).to redirect_to(event_path(event))
    expect(event.reload).to have_attributes(location: "Room 310", user_id: host.id)
  end

  it "allows the host to delete their event" do
    sign_in host
    path = event_path(event)

    expect { delete path }.to change(Event, :count).by(-1)
    expect(response).to redirect_to(events_path)
  end

  it "forbids another user from editing, updating or deleting a public event" do
    sign_in attendee

    get edit_event_path(event)
    expect(response).to have_http_status(:forbidden)

    patch event_path(event), params: { event: { location: "Room 310" } }
    expect(response).to have_http_status(:forbidden)

    delete event_path(event)
    expect(response).to have_http_status(:forbidden)
    expect(event.reload.location).to eq("Room 204")
  end
end
