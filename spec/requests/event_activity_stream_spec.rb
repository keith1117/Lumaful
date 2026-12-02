require "rails_helper"

RSpec.describe "Event activity stream", type: :request do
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
