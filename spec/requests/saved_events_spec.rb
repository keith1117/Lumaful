require "rails_helper"
require_relative "../../features/support/community_bdd_identity"

RSpec.describe "Saving events", type: :request do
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

  it "creates a saved event for the member who is signed in" do
    member = User.create!(name: "UserA", email: "usera@example.test")

    post "/events/#{event.id}/saved_event", headers: { CommunityBddIdentity::HEADER => member.id.to_s }

    expect(response.status).to be_between(200, 399)
    expect(SavedEvent.where(user: member, event: event).count).to eq(1)
  end

  it "redirects a visitor to sign in without saving the event" do
    path = "/events/#{event.id}/saved_event"

    expect { post path }.not_to change(SavedEvent, :count)
    expect(response).to redirect_to("/users/sign_in")
  end
end
