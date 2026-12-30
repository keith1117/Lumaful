require "rails_helper"

# Model specs for Attendee Matching (docs/attendee_matching.md): joining buddy
# matching through an RSVP.
RSpec.describe "EventRsvp buddy matching", type: :model do
  let(:host) { User.create!(name: "Event Host", email: "host@example.test") }
  let(:event) do
    Event.create!(user: host, title: "Robotics Hackathon", starts_at: 3.days.from_now,
                  visibility: Event::PUBLIC_VISIBILITY)
  end
  let(:jacob) { User.create!(name: "Jacob Elordi", email: "jacob@example.test") }

  it "is not open to buddies unless the attendee joins" do
    rsvp = EventRsvp.create!(event: event, user: jacob, status: EventRsvp::GOING)

    expect(rsvp.open_to_buddies).to be(false)
  end

  it "lets a Going attendee join buddy matching" do
    rsvp = EventRsvp.new(event: event, user: jacob, status: EventRsvp::GOING, open_to_buddies: true)

    expect(rsvp).to be_valid
  end

  it "does not let a Maybe attendee join buddy matching" do
    rsvp = EventRsvp.new(event: event, user: jacob, status: EventRsvp.response_status("maybe"),
                         open_to_buddies: true)

    expect(rsvp).not_to be_valid
    expect(rsvp.errors[:open_to_buddies]).to include("is only for attendees who are Going")
  end

  it "lists only the attendees looking for a buddy" do
    priya = User.create!(name: "Priya Shah", email: "priya@example.test")
    looking = EventRsvp.create!(event: event, user: jacob, status: EventRsvp::GOING, open_to_buddies: true)
    EventRsvp.create!(event: event, user: priya, status: EventRsvp::GOING)

    expect(EventRsvp.looking_for_buddies).to contain_exactly(looking)
  end
end
