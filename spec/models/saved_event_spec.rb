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

  it "requires a member" do
    saved_event = SavedEvent.new(event: event)

    expect(saved_event).not_to be_valid
    expect(saved_event.errors[:user]).to be_present
  end

  it "requires an event" do
    saved_event = SavedEvent.new(user: member)

    expect(saved_event).not_to be_valid
    expect(saved_event.errors[:event]).to be_present
  end

  it "rejects a second save for the same member and event" do
    SavedEvent.create!(user: member, event: event)

    expect do
      SavedEvent.create!(user: member, event: event)
    end.to raise_error(ActiveRecord::RecordNotUnique)
  end

  it "removes the deleted event's saves and keeps saves for other events" do
    saved_event = SavedEvent.create!(user: member, event: event)
    other_event = Event.create!(title: "Poetry Reading", user: event.user)
    other_save = SavedEvent.create!(user: member, event: other_event)

    event.destroy!

    expect(SavedEvent.exists?(saved_event.id)).to be(false)
    expect(SavedEvent.exists?(other_save.id)).to be(true)
  end

  it "removes the deleted member's saves and keeps other members' saves" do
    saved_event = SavedEvent.create!(user: member, event: event)
    other_save = SavedEvent.create!(user: event.user, event: event)

    member.destroy!

    expect(SavedEvent.exists?(saved_event.id)).to be(false)
    expect(SavedEvent.exists?(other_save.id)).to be(true)
  end
end
