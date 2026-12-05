require "rails_helper"

RSpec.describe "Events map view", type: :request do
  def events_map
    response.parsed_body.at_css('[data-controller~="map"][data-map-pins-value]')
  end

  def pins
    JSON.parse(events_map["data-map-pins-value"])
  end

  def create_mapped_event(title, latitude, longitude)
    create(:event, title: title).tap { |event| event.update_columns(latitude:, longitude:) }
  end

  describe "GET /events?view=map" do
    context "when some events have coordinates" do
      let!(:board_games) { create_mapped_event("Board Game Night", 40.7295, -73.9972) }

      before do
        create_mapped_event("Study Group", 40.7290, -73.9985)
        create(:event, title: "Virtual Trivia", online: true)
        get events_path(view: "map")
      end

      it "renders one pin per mappable event" do
        expect(pins.map { |pin| pin["title"] }).to contain_exactly("Board Game Night", "Study Group")
      end

      it "gives each pin its position and a link to the event" do
        pin = pins.find { |p| p["title"] == "Board Game Night" }

        expect(pin).to include("latitude" => 40.7295, "longitude" => -73.9972, "url" => event_path(board_games))
        expect(pin["date"]).to be_present
      end

      it "notes how many listed events aren't on the map" do
        expect(response.parsed_body.text).to include("1 listed event isn't on the map.")
      end

      it "links back to the list view" do
        expect(response.parsed_body.at_css("a[href='#{events_path}']")&.text).to eq("List View")
      end
    end

    context "when no events have coordinates" do
      before do
        create(:event, title: "Virtual Trivia", online: true)
        get events_path(view: "map")
      end

      it "shows the empty state instead of a map" do
        expect(response.parsed_body.text).to include("No events to show on the map yet.")
        expect(events_map).to be_nil
      end
    end
  end

  describe "GET /events" do
    it "shows the list with a link to the map view and no map" do
      create(:event, title: "Study Group")

      get events_path

      expect(response.parsed_body.text).to include("Study Group")
      expect(response.parsed_body.at_css("a[href='#{events_path(view: "map")}']")&.text).to eq("Map View")
      expect(events_map).to be_nil
    end
  end
end
