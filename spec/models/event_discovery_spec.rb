require "rails_helper"

# Model specs for Event Discovery (docs/event_discovery.md).
RSpec.describe Event, type: :model do
  let(:host) { User.create!(name: "Event Host", email: "host@example.test") }

  def create_event(title, category: nil, location: "Brooklyn", description: nil, starts_at: 3.days.from_now)
    event = Event.create!(user: host, title: title, category: category, location: location,
                          description: description, starts_at: 1.day.from_now, visibility: Event::PUBLIC_VISIBILITY)
    # New events can't start in the past, so move the start time after saving.
    event.update_columns(starts_at: starts_at)
    event
  end

  describe "category" do
    it "accepts every discovery category" do
      Event::CATEGORIES.each do |category|
        expect(Event.new(user: host, title: "Meetup", category: category)).to be_valid
      end
    end

    it "rejects a category that is not on the list" do
      event = Event.new(user: host, title: "Meetup", category: "Cooking")

      expect(event).not_to be_valid
      expect(event.errors[:category]).to include("is not included in the list")
    end

    it "still allows an event without a category" do
      expect(Event.new(user: host, title: "Meetup", category: nil)).to be_valid
    end
  end

  describe ".search" do
    let!(:hackathon) { create_event("Robotics Hackathon", description: "Build robots overnight") }
    let!(:reading_group) { create_event("AI Reading Group", description: "Discuss machine learning papers") }

    it "matches titles without caring about letter case" do
      expect(Event.search("HACKATHON")).to contain_exactly(hackathon)
    end

    it "matches descriptions and ignores extra spaces" do
      expect(Event.search("   machine   learning  ")).to contain_exactly(reading_group)
    end

    it "returns every event when the search is blank" do
      expect(Event.search("   ")).to contain_exactly(hackathon, reading_group)
      expect(Event.search(nil)).to contain_exactly(hackathon, reading_group)
    end

    it "treats % and _ as plain characters instead of wildcards" do
      expect(Event.search("%")).to be_empty
      expect(Event.search("_")).to be_empty
    end
  end

  describe ".in_category" do
    let!(:hackathon) { create_event("Robotics Hackathon", category: "Tech") }
    let!(:jazz) { create_event("Jazz in the Park", category: "Music") }

    it "keeps only events in that category" do
      expect(Event.in_category("Tech")).to contain_exactly(hackathon)
    end

    it "returns every event when no category is picked" do
      expect(Event.in_category("")).to contain_exactly(hackathon, jazz)
    end
  end

  describe ".near" do
    let!(:brooklyn) { create_event("Robotics Hackathon", location: "Brooklyn") }
    let!(:manhattan) { create_event("Jazz in the Park", location: "Manhattan") }

    it "matches part of the location without caring about letter case" do
      expect(Event.near("  manhat ")).to contain_exactly(manhattan)
    end

    it "returns every event when the location is blank" do
      expect(Event.near("")).to contain_exactly(brooklyn, manhattan)
    end
  end

  describe ".upcoming" do
    it "leaves out events that already started and events with no start time" do
      upcoming = create_event("Robotics Hackathon", starts_at: 3.days.from_now)
      create_event("Spring Career Fair", starts_at: 10.days.ago)
      create_event("Date TBD", starts_at: nil)

      expect(Event.upcoming).to contain_exactly(upcoming)
    end
  end

  describe "combining the discovery scopes" do
    it "only returns events that match the keyword, category and location together" do
      showdown = create_event("Trivia Showdown", category: "Tech", location: "Brooklyn")
      create_event("Trivia Concert", category: "Music", location: "Brooklyn")
      create_event("Trivia Uptown", category: "Tech", location: "Manhattan")
      create_event("Brooklyn Tech Social", category: "Tech", location: "Brooklyn")
      create_event("Old Trivia Night", category: "Tech", location: "Brooklyn", starts_at: 1.day.ago)

      results = Event.upcoming.search("trivia").in_category("Tech").near("Brooklyn")

      expect(results).to contain_exactly(showdown)
    end
  end

  describe ".discover" do
    it "leaves out canceled events" do
      hackathon = create_event("Robotics Hackathon")
      create_event("Rained Out Picnic").cancel!

      expect(Event.discover).to contain_exactly(hackathon)
    end

    it "keeps an event that already started until it ends" do
      happening_now = create_event("Robotics Hackathon", starts_at: 1.hour.ago)
      happening_now.update_columns(ends_at: 2.hours.from_now)

      expect(Event.discover).to include(happening_now)
    end
  end
end
