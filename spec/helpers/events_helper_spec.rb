require "rails_helper"

RSpec.describe EventsHelper, type: :helper do
  describe "#directions_url" do
    def destination_of(url)
      Rack::Utils.parse_query(URI.parse(url).query)
    end

    it "points Google Maps directions at the coordinates when the event has them" do
      event = build(:event, latitude: BigDecimal("40.7295"), longitude: BigDecimal("-73.9972"))

      url = helper.directions_url(event)

      expect(url).to start_with("https://www.google.com/maps/dir/?")
      expect(destination_of(url)).to eq("api" => "1", "destination" => "40.7295,-73.9972")
    end

    it "falls back to the address text when the event has no coordinates" do
      event = build(:event, location: "123 Nowhere Lane, Atlantis")

      expect(destination_of(helper.directions_url(event))["destination"]).to eq("123 Nowhere Lane, Atlantis")
    end

    it "returns nil when the event has neither coordinates nor an address" do
      expect(helper.directions_url(build(:event, location: ""))).to be_nil
    end

    it "returns nil for an online event" do
      expect(helper.directions_url(build(:event, online: true))).to be_nil
    end
  end

  describe "#event_map_pins" do
    # Same New York time and format as the event's details page (event_time_tag).
    it "describes each event with its position, title, date and page" do
      event = build_stubbed(:event, title: "Board Game Night", starts_at: Time.zone.local(2026, 12, 12, 19, 30),
                                    latitude: BigDecimal("40.7295"), longitude: BigDecimal("-73.9972"))

      expect(helper.event_map_pins([ event ])).to eq([
        { title: "Board Game Night", date: "December 12, 2026 at 2:30 PM", url: event_path(event),
          latitude: 40.7295, longitude: -73.9972 }
      ])
    end

    it "leaves the date out when the event has no start time" do
      event = build_stubbed(:event, starts_at: nil, ends_at: 2.days.from_now,
                                    latitude: BigDecimal("40.7295"), longitude: BigDecimal("-73.9972"))

      expect(helper.event_map_pins([ event ]).sole[:date]).to be_nil
    end
  end

  describe "#unmapped_events_note" do
    it "is nil when every listed event is on the map" do
      expect(helper.unmapped_events_note(0)).to be_nil
    end

    it "uses the singular for one event" do
      expect(helper.unmapped_events_note(1)).to eq("1 listed event isn't on the map.")
    end

    it "uses the plural for several events" do
      expect(helper.unmapped_events_note(3)).to eq("3 listed events aren't on the map.")
    end
  end
end
