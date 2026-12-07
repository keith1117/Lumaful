require "rails_helper"

# Hosts pick a category when they create or edit an event, so the discovery
# category filter works on real events and not just seeded ones.
RSpec.describe "Event category", type: :request do
  let(:password) { "CampusExample123!" }
  let(:host) { User.create!(name: "Event Host", email: "host@example.test", password: password) }

  def log_in(account)
    post user_session_path, params: { user: { email: account.email, password: password } }
  end

  def create_event(category:)
    post events_path, params: { event: { title: "Robotics Hackathon", user_id: host.id, starts_at: 3.days.from_now,
                                         location: "Brooklyn", visibility: Event::PUBLIC_VISIBILITY,
                                         category: category } }
  end

  it "offers every category in the event form" do
    log_in(host)

    get new_event_path

    options = Nokogiri::HTML(response.body).css("select[name='event[category]'] option").map { |option| option["value"] }
    expect(options).to include(*Event::CATEGORIES)
  end

  it "saves the category the host picks" do
    log_in(host)

    expect { create_event(category: "Tech") }.to change(Event, :count).by(1)
    expect(Event.last.category).to eq("Tech")
  end

  it "rejects a category that isn't on the list" do
    log_in(host)

    expect { create_event(category: "Cooking") }.not_to change(Event, :count)
    expect(response).to have_http_status(:unprocessable_content)
  end

  it "shows the category on the event page and in the JSON" do
    event = Event.create!(user: host, title: "Robotics Hackathon", category: "Tech", starts_at: 3.days.from_now,
                          visibility: Event::PUBLIC_VISIBILITY)

    get event_path(event)
    expect(Nokogiri::HTML(response.body).css("#event_#{event.id}").text).to include("Category:", "Tech")

    get event_path(event, format: :json)
    expect(response.parsed_body["category"]).to eq("Tech")
  end
end
