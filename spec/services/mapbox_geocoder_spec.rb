require "rails_helper"

RSpec.describe MapboxGeocoder do
  let(:address) { "70 Washington Square S, New York, NY" }

  subject(:geocoder) { described_class.new(access_token: "test-token") }

  describe "#geocode" do
    context "when Mapbox finds the address" do
      before { stub_mapbox_location(address, 40.7295, -73.9972) }

      it "returns a found result with the coordinates" do
        result = geocoder.geocode(address)

        expect(result).to be_found
        expect(result.latitude).to eq(40.7295)
        expect(result.longitude).to eq(-73.9972)
      end

      # With autocomplete on, Mapbox treats the address as a partial search and
      # matched "370 Jay St, Brooklyn" to "370 Day Street, Brooklyn, Connecticut".
      it "matches the full address rather than autocompleting a partial one" do
        geocoder.geocode(address)

        expect(mapbox_geocode_request(address).with(query: hash_including("autocomplete" => "false")))
          .to have_been_made.once
      end

      it "returns the address Mapbox matched" do
        expect(geocoder.geocode(address).place_name).to eq(address)
      end

      it "asks for one match and sends the access token" do
        geocoder.geocode(address)

        expect(mapbox_geocode_request(address).with(query: hash_including("limit" => "1", "access_token" => "test-token")))
          .to have_been_made.once
      end
    end

    context "when Mapbox has no match for the address" do
      it "returns a not_found result without coordinates" do
        result = geocoder.geocode("123 Nowhere Lane, Atlantis")

        expect(result.status).to eq(:not_found)
        expect(result).not_to be_found
        expect([ result.latitude, result.longitude ]).to eq([ nil, nil ])
      end
    end

    context "when Mapbox matches a place without a full address" do
      before do
        stub_request(:get, MapboxHelpers::FORWARD_GEOCODE_URL).to_return(
          status: 200, headers: { "Content-Type" => "application/json" },
          body: { features: [ { geometry: { coordinates: [ -73.9654, 40.7829 ] },
                                properties: { name: "Central Park" } } ] }.to_json)
      end

      it "returns the place's name" do
        expect(geocoder.geocode("Central Park").place_name).to eq("Central Park")
      end
    end

    context "when no access token is configured" do
      subject(:geocoder) { described_class.new(access_token: nil) }

      it "returns an error result without calling Mapbox" do
        expect(geocoder.geocode(address).status).to eq(:error)
        expect(a_request(:get, MapboxHelpers::FORWARD_GEOCODE_URL)).not_to have_been_made
      end
    end

    context "when the address is blank" do
      it "returns not_found without calling Mapbox" do
        expect(geocoder.geocode("  ").status).to eq(:not_found)
        expect(a_request(:get, MapboxHelpers::FORWARD_GEOCODE_URL)).not_to have_been_made
      end
    end

    context "when the Mapbox request times out" do
      before { stub_mapbox_unavailable }

      it "returns an error result instead of raising" do
        expect(geocoder.geocode(address).status).to eq(:error)
      end
    end

    context "when Mapbox rejects the request" do
      before do
        stub_request(:get, MapboxHelpers::FORWARD_GEOCODE_URL).to_return(status: 401, body: { message: "Not Authorized" }.to_json)
      end

      it "returns an error result" do
        expect(geocoder.geocode(address).status).to eq(:error)
      end
    end

    context "when Mapbox returns a malformed body" do
      before { stub_request(:get, MapboxHelpers::FORWARD_GEOCODE_URL).to_return(status: 200, body: "<html>") }

      it "returns an error result" do
        expect(geocoder.geocode(address).status).to eq(:error)
      end
    end
  end

  describe ".geocode" do
    it "geocodes with a new geocoder" do
      stub_mapbox_location(address, 40.7295, -73.9972)

      expect(described_class.geocode(address)).to be_found
    end
  end
end
