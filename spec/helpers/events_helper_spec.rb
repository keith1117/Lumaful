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
end
