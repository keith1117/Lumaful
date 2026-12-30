require "rails_helper"

RSpec.describe "School event access", type: :request do
  let(:password) { "CampusExample123!" }
  let(:school) { School.create!(name: "Example University") }
  let(:community) { Community.create!(name: "Example University Film Club", school: school) }
  let(:host) { User.create!(name: "Event Host", email: "host@example.test") }
  let(:member) do
    User.create!(name: "UserA", email: "usera@example.test", password: password,
      verified_school: school, school_verified_at: Time.current)
  end
  let(:restricted_event) do
    Event.create!(title: "Film Club Screening", user: host, community: community, visibility: Event::SCHOOL_VISIBILITY,
      starts_at: Time.utc(2027, 4, 8, 22), location: "Screening Room")
  end

  def log_in
    post user_session_path, params: { user: { email: member.email, password: password } }
    expect(response).to have_http_status(:redirect)
  end

  it "requires a login for restricted JSON details" do
    get "/api/v1/events/#{restricted_event.id}"

    expect(response).to have_http_status(:unauthorized)
    expect(response.media_type).to eq("application/json")
    expect(response.body).not_to include(restricted_event.title, restricted_event.location)
  end

  it "filters JSON results and rejects direct access without active membership" do
    public_event = Event.create!(title: "Campus Game Night", user: host, visibility: Event::PUBLIC_VISIBILITY)
    hidden_event = restricted_event
    log_in

    get "/api/v1/events"
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.map { |row| row.fetch("id") }).to eq([ public_event.id ])

    get "/api/v1/events/#{hidden_event.id}"
    expect(response).to have_http_status(:forbidden)
    expect(response.body).not_to include(hidden_event.title, hidden_event.location)
  end

  it "shows the full school event in HTML and JSON to an eligible member" do
    event = restricted_event
    event.update!(description: "A campus film and discussion")
    member.community_memberships.create!(community: community)
    log_in

    get event_path(event)
    expect(response).to have_http_status(:ok)
    expect(response.body).to include(event.title, "April 8, 2027 at 6:00 PM", event.location, event.description)

    get "/api/v1/events/#{event.id}"
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body).to include("title" => event.title, "description" => event.description)
  end

  context "when a signed-in student has not verified a school email" do
    let(:unverified) { User.create!(name: "New Student", email: "new@campus.test", password: password) }

    before { post user_session_path, params: { user: { email: unverified.email, password: password } } }

    it "asks them to verify instead of showing the school event" do
      get event_path(restricted_event)

      expect(response).to have_http_status(:forbidden)
      expect(response.body).to include("Verify your school email to view this event.")
      expect(response.body).not_to include(restricted_event.title, restricted_event.location)
    end

    it "does not offer an RSVP button" do
      get event_path(restricted_event)

      expect(response.body).not_to include("Going")
    end
  end

  it "keeps the general message for a verified student outside the event's community" do
    log_in

    get event_path(restricted_event)

    expect(response).to have_http_status(:forbidden)
    expect(response.body).to include("You do not have access to this event.")
    expect(response.body).not_to include("Verify your school email")
  end
end
