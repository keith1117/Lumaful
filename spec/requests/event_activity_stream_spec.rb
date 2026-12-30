require "rails_helper"

RSpec.describe "Event activity stream", type: :request do
  let(:password) { "CampusExample123!" }
  let(:host) { User.create!(name: "Morgan Host", email: "morgan@example.test", password: password) }

  it "shows recorded activity types and messages newest first" do
    event = host.events.create!(title: "Club Showcase", starts_at: 10.days.from_now, location: "Campus Center", visibility: 0)
    event.event_posts.create!(user: host, activity_kind: "rsvp_update", body: "Alex RSVP'd Going", created_at: 30.minutes.ago)
    event.event_posts.create!(user: host, activity_kind: "comment", body: "Is there a dress code?", created_at: 10.minutes.ago)
    event.event_posts.create!(user: host, activity_kind: "host_update", body: "Room changed to 205", created_at: 20.minutes.ago)

    get event_path(event)

    entries = Nokogiri::HTML(response.body).css("#event-activity-stream [data-activity-entry]")
    displayed_activity = entries.map do |entry|
      [ entry["data-activity-kind"], entry.at_css("[data-activity-body]").text ]
    end
    expect(displayed_activity).to eq([
      [ "comment", "Is there a dress code?" ],
      [ "host_update", "Room changed to 205" ],
      [ "rsvp_update", "Alex RSVP'd Going" ]
    ])
  end

  it "shows an empty stream when only another event has activity" do
    event = host.events.create!(title: "Club Showcase", starts_at: 10.days.from_now, location: "Campus Center", visibility: 0)
    other_event = host.events.create!(title: "Board Game Night", starts_at: 12.days.from_now, location: "Campus Center", visibility: 0)
    other_event.event_posts.create!(user: host, body: "Games start soon")

    get event_path(event)

    expect(response.body).to include("No activity yet.")
    expect(response.body).not_to include("Games start soon")
  end

  it "shows recorded activity to a signed-in host of a private event" do
    event = host.events.create!(title: "Private rehearsal", visibility: Event::PRIVATE_VISIBILITY)
    event.event_posts.create!(user: host, body: "Private rehearsal notes")
    post user_session_path, params: { user: { email: host.email, password: password } }

    get event_path(event)

    expect(response).to have_http_status(:ok)
    stream = Nokogiri::HTML(response.body).at_css("#event-activity-stream")
    expect(stream).to be_present
    expect(stream.text).to include("Private rehearsal notes")
  end

  it "uses event visibility for the separate post list and details" do
    public_event = host.events.create!(title: "Public event", visibility: Event::PUBLIC_VISIBILITY)
    private_event = host.events.create!(title: "Private rehearsal", visibility: Event::PRIVATE_VISIBILITY)
    public_event.event_posts.create!(user: host, body: "Public details")
    private_post = private_event.event_posts.create!(user: host, body: "Private rehearsal notes")

    get event_posts_path(format: :json)
    expect(response.parsed_body.pluck("body")).to eq([ "Public details" ])

    get event_post_path(private_post)
    expect(response).to redirect_to(new_user_session_path)
  end
end
