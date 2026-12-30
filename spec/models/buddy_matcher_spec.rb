require "rails_helper"

# Who shows up in an attendee's buddy matches for an event.
RSpec.describe "BuddyMatcher", type: :model do
  let(:host) { User.create!(name: "Event Host", email: "host@example.test") }
  let(:event) do
    Event.create!(user: host, title: "Robotics Hackathon", starts_at: 3.days.from_now,
                  visibility: Event::PUBLIC_VISIBILITY)
  end
  let(:jacob) { attendee("Jacob Elordi", %w[Tech Music]) }

  def attendee(name, interests, status: EventRsvp::GOING, open_to_buddies: true)
    user = User.create!(name: name, email: "#{name.parameterize}@example.test")
    user.replace_interests!(interests)
    EventRsvp.create!(event: event, user: user, status: status, open_to_buddies: open_to_buddies)
    user
  end

  def matches_for(user)
    BuddyMatcher.new(event, user).matches.map { |match| [ match.user.name, match.shared_interests ] }
  end

  it "lists people who share my interests, most shared first, with what we share" do
    attendee("Priya Shah", %w[Tech])
    attendee("Riley Chen", %w[Music Tech])

    expect(matches_for(jacob)).to eq([
      [ "Riley Chen", %w[Music Tech] ],
      [ "Priya Shah", %w[Tech] ]
    ])
  end

  it "breaks ties by name" do
    attendee("Sam Lee", %w[Tech])
    attendee("Priya Shah", %w[Tech])

    expect(matches_for(jacob).map(&:first)).to eq([ "Priya Shah", "Sam Lee" ])
  end

  it "leaves out people with no shared interests, people not looking and people not Going" do
    attendee("Sam Lee", %w[Sports])
    attendee("Jordan Park", %w[Tech Music], open_to_buddies: false)
    attendee("Casey Moore", %w[Tech], status: EventRsvp.response_status("maybe"), open_to_buddies: false)

    expect(matches_for(jacob)).to be_empty
  end

  it "never matches me with myself" do
    expect(matches_for(jacob)).to be_empty
  end

  it "shows nobody until I join buddy matching myself" do
    attendee("Priya Shah", %w[Tech])
    not_looking = attendee("Alex Rivera", %w[Tech], open_to_buddies: false)

    expect(matches_for(not_looking)).to be_empty
  end
end
