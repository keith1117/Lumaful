require "rails_helper"

RSpec.describe "SavedEvent", type: :model do
  it "stores the member and event" do
    member = User.create!(name: "UserA", email: "usera@example.test")
    host = User.create!(name: "UserB", email: "userb@example.test")
    event = Event.create!(title: "Campus Game Night", user: host)

    saved_event = SavedEvent.create!(user: member, event: event)

    expect(saved_event.reload).to have_attributes(user: member, event: event)
  end
end
