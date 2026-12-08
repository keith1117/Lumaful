require "rails_helper"

# The User side of User Interests: picking interests and getting recommendations.
RSpec.describe User, type: :model do
  let(:user) { User.create!(name: "Jacob Elordi", email: "jacob@example.test") }

  def interest_names(account)
    account.reload.interests.map(&:name).sort
  end

  describe "#replace_interests!" do
    it "saves the interests the user picked" do
      user.replace_interests!(%w[Tech Music])

      expect(interest_names(user)).to eq(%w[Music Tech])
    end

    it "replaces the old interests instead of adding to them" do
      user.replace_interests!(%w[Tech Music])
      user.replace_interests!(%w[Tech])

      expect(interest_names(user)).to eq(%w[Tech])
    end

    it "saves a repeated interest only once, even with different case and spaces" do
      user.replace_interests!([ "Tech", "  tech " ])

      expect(interest_names(user)).to eq(%w[Tech])
      expect(Interest.count).to eq(1)
    end

    it "ignores blank entries" do
      user.replace_interests!([ "Tech", "", "   " ])

      expect(interest_names(user)).to eq(%w[Tech])
    end

    it "removes every interest when given an empty list" do
      user.replace_interests!(%w[Tech])
      user.replace_interests!(nil)

      expect(interest_names(user)).to be_empty
    end

    it "changes nothing when one of the names is too long" do
      user.replace_interests!(%w[Art])

      expect do
        user.replace_interests!([ "Tech", "Competitive underwater basket weaving club" ])
      end.to raise_error(ActiveRecord::RecordInvalid)

      expect(interest_names(user)).to eq(%w[Art])
      expect(Interest.where(name: "Tech")).not_to exist
    end

    it "allows 10 interests but changes nothing when given more than 10" do
      ten = (1..10).map { |number| "Interest #{number}" }
      user.replace_interests!(ten)

      expect do
        user.replace_interests!(ten + [ "One too many" ])
      end.to raise_error(ActiveRecord::RecordInvalid, /up to 10 interests/)

      expect(user.reload.interests.count).to eq(10)
    end
  end

  describe "#recommended_events" do
    let(:host) { User.create!(name: "Event Host", email: "host@example.test") }

    def create_event(title, category:, starts_at: 3.days.from_now, visibility: Event::PUBLIC_VISIBILITY)
      event = Event.create!(user: host, title: title, category: category, starts_at: 1.day.from_now, visibility: visibility)
      # New events can't start in the past, so move the start time after saving.
      event.update_columns(starts_at: starts_at)
      event
    end

    it "lists upcoming events in the user's interests, soonest first" do
      later = create_event("AI Reading Group", category: "Tech", starts_at: 7.days.from_now)
      sooner = create_event("Robotics Hackathon", category: "Tech", starts_at: 3.days.from_now)
      create_event("Jazz in the Park", category: "Music")
      user.replace_interests!(%w[Tech])

      expect(user.recommended_events).to eq([ sooner, later ])
    end

    it "leaves out past events and private events the user can't see" do
      create_event("Old Hackathon", category: "Tech", starts_at: 2.days.ago)
      create_event("Founders Tech Dinner", category: "Tech", visibility: Event::PRIVATE_VISIBILITY)
      user.replace_interests!(%w[Tech])

      expect(user.recommended_events).to be_empty
    end

    it "leaves out events the host canceled" do
      create_event("Rained Out Hackathon", category: "Tech").cancel!
      user.replace_interests!(%w[Tech])

      expect(user.recommended_events).to be_empty
    end

    it "still matches an interest that was saved in lowercase" do
      hackathon = create_event("Robotics Hackathon", category: "Tech")
      user.interests << Interest.create!(name: "tech")

      expect(user.recommended_events).to eq([ hackathon ])
    end

    it "is empty when the user has no interests" do
      create_event("Robotics Hackathon", category: "Tech")

      expect(user.recommended_events).to be_empty
    end
  end
end
