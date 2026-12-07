require "rails_helper"

RSpec.describe NominatimGeocoder do
  let(:address) { "70 Washington Square S, New York, NY" }

  subject(:geocoder) { described_class.new }

  describe "#geocode" do
    context "when Nominatim finds the address" do
      before { stub_geocoder_location(address, 40.7295, -73.9972) }

      it "returns a found result with the coordinates" do
        result = geocoder.geocode(address)

        expect(result).to be_found
        expect(result.latitude).to eq(40.7295)
        expect(result.longitude).to eq(-73.9972)
      end

      it "returns the address Nominatim matched" do
        expect(geocoder.geocode(address).place_name).to eq(address)
      end

      it "asks for one match as JSON" do
        geocoder.geocode(address)

        expect(geocode_request(address).with(query: hash_including("limit" => "1", "format" => "jsonv2")))
          .to have_been_made.once
      end

      # Nominatim's usage policy rejects requests that don't identify the app.
      it "identifies the app in the User-Agent header" do
        geocoder.geocode(address)

        expect(geocode_request(address).with(headers: { "User-Agent" => described_class::USER_AGENT }))
          .to have_been_made.once
      end
    end

    context "when Nominatim has no match for the address" do
      it "returns a not_found result without coordinates" do
        result = geocoder.geocode("123 Nowhere Lane, Atlantis")

        expect(result.status).to eq(:not_found)
        expect(result).not_to be_found
        expect([ result.latitude, result.longitude ]).to eq([ nil, nil ])
      end
    end

    context "when the address is blank" do
      it "returns not_found without calling Nominatim" do
        expect(geocoder.geocode("  ").status).to eq(:not_found)
        expect(geocode_request).not_to have_been_made
      end
    end

    context "when the Nominatim request times out" do
      before { stub_geocoder_unavailable }

      it "returns an error result instead of raising" do
        expect(geocoder.geocode(address).status).to eq(:error)
      end
    end

    context "when Nominatim rejects the request" do
      before { stub_request(:get, GeocoderHelpers::SEARCH_URL).to_return(status: 429, body: "Too Many Requests") }

      it "returns an error result" do
        expect(geocoder.geocode(address).status).to eq(:error)
      end
    end

    context "when Nominatim returns a malformed body" do
      before { stub_request(:get, GeocoderHelpers::SEARCH_URL).to_return(status: 200, body: "<html>") }

      it "returns an error result" do
        expect(geocoder.geocode(address).status).to eq(:error)
      end
    end
  end

  describe ".geocode" do
    it "geocodes with a new geocoder" do
      stub_geocoder_location(address, 40.7295, -73.9972)

      expect(described_class.geocode(address)).to be_found
    end
  end
end
