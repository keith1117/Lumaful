require "rails_helper"

RSpec.describe "Event discovery", type: :request do
  let(:password) { "CampusExample123!" }
  let(:host) { User.create!(name: "Event Host", email: "host@example.test", password: password) }

  let!(:hackathon) { create_event("Robotics Hackathon", category: "Tech", location: "Brooklyn") }
  let!(:jazz) { create_event("Jazz in the Park", category: "Music", location: "Manhattan") }
  let!(:reading_group) { create_event("AI Reading Group", category: "Tech", location: "Manhattan") }
  let!(:career_fair) { create_event("Spring Career Fair", category: "Business", starts_at: 10.days.ago) }
  let!(:founders_dinner) do
    create_event("Founders Dinner", category: "Business", visibility: Event::PRIVATE_VISIBILITY)
  end

  def create_event(title, category:, location: "Brooklyn", starts_at: 3.days.from_now,
                   visibility: Event::PUBLIC_VISIBILITY)
    event = Event.create!(user: host, title: title, category: category, location: location,
                          starts_at: 1.day.from_now, visibility: visibility)
    # New events can't start in the past, so move the start time after saving.
    event.update_columns(starts_at: starts_at)
    event
  end

  def log_in(account)
    post user_session_path, params: { user: { email: account.email, password: password } }
  end

  # Only the text inside the results list, so titles elsewhere on the page don't count.
  def discovery_results
    Nokogiri::HTML(response.body).css("#discovery-results").text
  end

  describe "GET /events" do
    it "lists only the events that match the search" do
      get events_path, params: { q: "hackathon" }

      expect(response).to have_http_status(:ok)
      expect(discovery_results).to include("Robotics Hackathon")
      expect(discovery_results).not_to include("Jazz in the Park", "AI Reading Group")
    end

    it "uses the category and location filters together" do
      get events_path, params: { category: "Tech", location: "Manhattan" }

      expect(discovery_results).to include("AI Reading Group")
      expect(discovery_results).not_to include("Robotics Hackathon", "Jazz in the Park")
    end

    it "shows a message and keeps the search text when nothing matches" do
      get events_path, params: { q: "underwater basket weaving" }

      expect(response.body).to include("No events match your search.")
      expect(response.body).to include('value="underwater basket weaving"')
    end

    it "hides past events and other people's private events from visitors" do
      get events_path

      expect(discovery_results).to include("Robotics Hackathon", "Jazz in the Park", "AI Reading Group")
      expect(discovery_results).not_to include("Spring Career Fair", "Founders Dinner")
    end

    it "keeps showing an event that is still going" do
      jazz.update_columns(starts_at: 1.hour.ago, ends_at: 2.hours.from_now)

      get events_path

      expect(discovery_results).to include("Jazz in the Park")
    end

    it "hides events the host canceled" do
      jazz.cancel!

      get events_path

      expect(discovery_results).to include("Robotics Hackathon")
      expect(discovery_results).not_to include("Jazz in the Park")
    end

    it "lets the host find their own private event" do
      log_in(host)
      get events_path, params: { q: "founders" }

      expect(discovery_results).to include("Founders Dinner")
      expect(discovery_results).not_to include("Robotics Hackathon")
    end

    it "shows the empty message instead of an error for a category that doesn't exist" do
      get events_path, params: { category: "Cooking" }

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("No events match your search.")
    end
  end

  describe "GET /events/:id for a private event" do
    it "sends a visitor to sign in with a clear message" do
      get event_path(founders_dinner)

      expect(response).to redirect_to(new_user_session_path)
      follow_redirect!
      expect(response.body).to include("Sign in to view this event.")
      expect(response.body).not_to include("Founders Dinner")
    end
  end
end
