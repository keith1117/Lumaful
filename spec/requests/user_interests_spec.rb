require "rails_helper"

RSpec.describe "User interests", type: :request do
  let(:password) { "CampusExample123!" }
  let(:jacob) { User.create!(name: "Jacob Elordi", email: "jacob@example.test", password: password) }
  let(:priya) { User.create!(name: "Priya Shah", email: "priya@example.test", password: password) }

  def log_in(account)
    post user_session_path, params: { user: { email: account.email, password: password } }
  end

  def interest_names(account)
    account.reload.interests.map(&:name).sort
  end

  def page_html
    Nokogiri::HTML(response.body)
  end

  describe "GET /profile/interests" do
    it "sends a visitor to sign in" do
      get "/profile/interests"

      expect(response).to redirect_to(new_user_session_path)
    end

    it "shows every preset with my interests ticked" do
      jacob.replace_interests!(%w[Tech])
      log_in(jacob)

      get "/profile/interests"

      expect(response).to have_http_status(:ok)
      expect(page_html.css("input[type=checkbox]").map { |box| box["value"] }).to include(*Interest::PRESETS)
      expect(page_html.at_css("input[type=checkbox][value=Tech]")["checked"]).to be_present
      expect(page_html.at_css("input[type=checkbox][value=Music]")["checked"]).to be_nil
    end

    it "asks me to pick some when I have none" do
      log_in(jacob)

      get "/profile/interests"

      expect(response.body).to include("You haven't picked any interests yet.")
    end
  end

  describe "PATCH /profile/interests" do
    it "saves the ticked and custom interests" do
      log_in(jacob)

      patch "/profile/interests", params: { interest_names: %w[Tech Music], custom_interest: "Chess" }

      expect(response).to redirect_to("/profile/interests")
      follow_redirect!
      expect(response.body).to include("Your interests were saved.")
      expect(interest_names(jacob)).to eq(%w[Chess Music Tech])
    end

    it "removes every interest when nothing is ticked" do
      jacob.replace_interests!(%w[Tech])
      log_in(jacob)

      patch "/profile/interests", params: { custom_interest: "" }
      follow_redirect!

      expect(interest_names(jacob)).to be_empty
      expect(response.body).to include("You haven't picked any interests yet.")
    end

    it "rejects a custom interest over 30 characters and keeps the old list" do
      jacob.replace_interests!(%w[Art])
      log_in(jacob)

      patch "/profile/interests", params: { interest_names: %w[Tech],
                                            custom_interest: "Competitive underwater basket weaving club" }

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("Each interest must be 30 characters or fewer.")
      expect(interest_names(jacob)).to eq(%w[Art])
    end

    it "rejects more than 10 interests" do
      log_in(jacob)

      patch "/profile/interests", params: { interest_names: (1..11).map { |number| "Interest #{number}" } }

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include("You can pick up to 10 interests.")
      expect(interest_names(jacob)).to be_empty
    end

    it "does not let me change another student's interests" do
      priya.replace_interests!(%w[Art])
      log_in(jacob)

      patch "/profile/interests", params: { user_id: priya.id, interest_names: %w[Sports] }

      expect(response).to redirect_to("/profile/interests")
      follow_redirect!
      expect(response.body).to include("You can only edit your own interests.")
      expect(interest_names(priya)).to eq(%w[Art])
      expect(interest_names(jacob)).to be_empty
    end

    it "sends a visitor to sign in without saving anything" do
      patch "/profile/interests", params: { interest_names: %w[Tech] }

      expect(response).to redirect_to(new_user_session_path)
      expect(UserInterest.count).to eq(0)
    end
  end

  describe "GET /users/:id" do
    it "lists the user's interests on their profile" do
      jacob.replace_interests!(%w[Tech Music])

      get user_path(jacob)

      expect(page_html.css("#user-interests li").map(&:text).sort).to eq(%w[Music Tech])
    end
  end

  describe "recommended events on GET /events" do
    let(:host) { User.create!(name: "Event Host", email: "host@example.test") }

    before do
      Event.create!(user: host, title: "Robotics Hackathon", category: "Tech", starts_at: 3.days.from_now,
                    visibility: Event::PUBLIC_VISIBILITY)
      Event.create!(user: host, title: "Jazz in the Park", category: "Music", starts_at: 5.days.from_now,
                    visibility: Event::PUBLIC_VISIBILITY)
    end

    it "recommends events that match my interests" do
      jacob.replace_interests!(%w[Tech])
      log_in(jacob)

      get events_path

      recommended = page_html.css("#recommended-events").text
      expect(recommended).to include("Robotics Hackathon")
      expect(recommended).not_to include("Jazz in the Park")
    end

    it "saves a preset typed in lowercase as the preset and recommends its events" do
      log_in(jacob)

      patch "/profile/interests", params: { custom_interest: "tech" }
      get user_path(jacob)
      expect(page_html.css("#user-interests li").map(&:text)).to eq(%w[Tech])

      get events_path
      expect(page_html.css("#recommended-events").text).to include("Robotics Hackathon")
    end

    it "stops recommending an event once it is canceled" do
      Event.find_by!(title: "Robotics Hackathon").cancel!
      jacob.replace_interests!(%w[Tech])
      log_in(jacob)

      get events_path

      expect(page_html.css("#recommended-events").text).not_to include("Robotics Hackathon")
    end

    it "tells me when nothing matches my interests" do
      jacob.replace_interests!(%w[Sports])
      log_in(jacob)

      get events_path

      expect(page_html.css("#recommended-events").text).to include(
        "No recommended events right now. Try adding more interests."
      )
    end

    it "asks a visitor to sign in instead of showing recommendations" do
      get events_path

      expect(page_html.css("#recommended-events")).to be_empty
      expect(response.body).to include("Sign in and pick your interests to get recommendations.")
    end
  end
end
