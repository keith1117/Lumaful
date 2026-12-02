require "rails_helper"
require_relative "../../features/support/community_bdd_identity"

RSpec.describe "Saving events", type: :request do
  it "creates a saved event for the member who is signed in" do
    member = User.create!(name: "UserA", email: "usera@example.test")
    host = User.create!(name: "Event Host", email: "host@example.test")
    event = Event.create!(
      user: host,
      title: "Campus Game Night",
      starts_at: 1.week.from_now,
      location: "Room 204",
      visibility: Event.defined_enums.fetch("visibility", {}).fetch("public", 0)
    )

    post "/events/#{event.id}/saved_event", headers: { CommunityBddIdentity::HEADER => member.id.to_s }

    expect(response.status).to be_between(200, 399)
    expect(SavedEvent.where(user: member, event: event).count).to eq(1)
  end
end
