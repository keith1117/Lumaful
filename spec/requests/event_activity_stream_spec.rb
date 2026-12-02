require "rails_helper"

RSpec.describe "Event activity stream", type: :request do
  it "shows recorded activity types and messages newest first" do
    host = User.create!(name: "Morgan Host", email: "morgan@example.test")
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
    host = User.create!(name: "Morgan Host", email: "morgan@example.test")
    event = host.events.create!(title: "Club Showcase", starts_at: 10.days.from_now, location: "Campus Center", visibility: 0)
    other_event = host.events.create!(title: "Board Game Night", starts_at: 12.days.from_now, location: "Campus Center", visibility: 0)
    other_event.event_posts.create!(user: host, body: "Games start soon")

    get event_path(event)

    expect(response.body).to include("No activity yet.")
    expect(response.body).not_to include("Games start soon")
  end
end
