require "rails_helper"

RSpec.describe "Event locations", type: :request do
  let(:address) { "70 Washington Square S, New York, NY" }
  let(:host) { create(:user) }
  let(:not_found_warning) { "We couldn't find that address on the map. Check the address and try again." }

  def event_params(**overrides)
    { title: "Board Game Night", starts_at: 3.days.from_now,
      location: address, visibility: "public" }.merge(overrides)
  end

  # Page text with HTML entities decoded, so messages with apostrophes match.
  def page_text
    response.parsed_body.text
  end

  def map_container
    Nokogiri::HTML(response.body).at_css('[data-controller~="map"][data-map-latitude-value]')
  end

  def directions_link
    Nokogiri::HTML(response.body).css("a").find { |a| a.text.strip == "Get Directions" }
  end

  describe "GET /events/:id" do
    context "for an in-person event with coordinates" do
      before { stub_geocoder_location(address, 40.7295, -73.9972) }

      it "shows the address with a map pinned at the venue" do
        get event_path(create(:event, location: address))

        expect(response.body).to include(address)
        expect(map_container["data-map-latitude-value"]).to eq("40.7295")
        expect(map_container["data-map-longitude-value"]).to eq("-73.9972")
      end

      it "links to directions in a new tab" do
        get event_path(create(:event, location: address))

        expect(directions_link["href"]).to include("destination=40.7295%2C-73.9972")
        expect(directions_link["target"]).to eq("_blank")
        expect(directions_link["rel"]).to include("noopener")
      end
    end

    context "for an in-person event whose address was not found" do
      it "shows the address and directions but no map" do
        get event_path(create(:event, location: "123 Nowhere Lane, Atlantis"))

        expect(response.body).to include("123 Nowhere Lane, Atlantis")
        expect(map_container).to be_nil
        expect(directions_link["href"]).to include("destination=123+Nowhere+Lane%2C+Atlantis")
      end
    end

    context "for an online event" do
      it "says it is online and offers no map or directions" do
        get event_path(create(:event, online: true))

        expect(response.body).to include("Online event")
        expect(map_container).to be_nil
        expect(directions_link).to be_nil
      end
    end

    context "for an in-person event without venue details" do
      it "says the venue address is unavailable and offers no directions" do
        get event_path(create(:event, location: ""))

        expect(response.body).to include("Venue address unavailable.")
        expect(directions_link).to be_nil
      end
    end
  end

  describe "POST /events" do
    before { sign_in host }

    it "tells the host where the geocoder placed the address" do
      stub_geocoder_location(address, 40.7295, -73.9972)

      post events_path, params: { event: event_params }
      follow_redirect!

      expect(page_text).to include("Mapped to #{address}. If that's not the right place, edit the address.")
    end

    it "warns the host when the geocoder can't find the address, but still creates the event" do
      expect {
        post events_path, params: { event: event_params(location: "123 Nowhere Lane, Atlantis") }
      }.to change(Event, :count).by(1)

      follow_redirect!
      expect(response.body).to include("Event was successfully created.")
      expect(page_text).to include(not_found_warning)
    end

    it "creates the event without a warning when the geocoder is unavailable" do
      stub_geocoder_unavailable

      expect { post events_path, params: { event: event_params } }.to change(Event, :count).by(1)

      follow_redirect!
      expect(page_text).not_to include(not_found_warning)
      expect(page_text).not_to include("Mapped to")
    end

    it "does not geocode an online event" do
      post events_path, params: { event: event_params(online: "1") }

      expect(Event.last).to be_online
      expect(geocode_request(address)).not_to have_been_made
    end
  end

  describe "PATCH /events/:id" do
    before { sign_in host }

    it "removes the pin without a warning when the host clears the address" do
      stub_geocoder_location(address, 40.7295, -73.9972)
      event = create(:event, user: host, location: address)

      patch event_path(event), params: { event: { location: "" } }
      follow_redirect!

      expect(event.reload.latitude).to be_nil
      expect(page_text).not_to include(not_found_warning)
    end

    it "moves the map when the address changes" do
      stub_geocoder_location(address, 40.7295, -73.9972)
      stub_geocoder_location("60 Washington Square S, New York, NY", 40.7290, -73.9985)
      event = create(:event, user: host, location: address)

      patch event_path(event), params: { event: { location: "60 Washington Square S, New York, NY" } }

      expect(event.reload.latitude).to eq(BigDecimal("40.7290"))
      expect(event.longitude).to eq(BigDecimal("-73.9985"))
    end

    it "does not repeat where the address was placed when the address is unchanged" do
      stub_geocoder_location(address, 40.7295, -73.9972)
      event = create(:event, user: host, location: address)

      patch event_path(event), params: { event: { title: "Renamed" } }
      follow_redirect!

      expect(page_text).not_to include("Mapped to")
    end

    it "warns the host when the new address can't be found" do
      event = create(:event, user: host)

      patch event_path(event), params: { event: { location: "123 Nowhere Lane, Atlantis" } }
      follow_redirect!

      expect(page_text).to include(not_found_warning)
    end
  end
end
