require "rails_helper"

RSpec.describe "SavedEvent", type: :model do
  let(:member) { User.create!(name: "UserA", email: "usera@example.test") }
  let(:event) do
    host = User.create!(name: "UserB", email: "userb@example.test")
    Event.create!(title: "Campus Game Night", user: host)
  end

  it "stores the member and event" do
    saved_event = SavedEvent.create!(user: member, event: event)

    expect(saved_event.reload).to have_attributes(user: member, event: event)
  end

  it "rejects a second save for the same member and event" do
    SavedEvent.create!(user: member, event: event)

    expect do
      SavedEvent.create!(user: member, event: event)
    end.to raise_error(ActiveRecord::RecordNotUnique)
  end
end
