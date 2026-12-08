require "webmock/cucumber"

# No scenario may reach the real geocoding API. Capybara's in-process driver
# doesn't use the network, and localhost stays allowed for browser drivers.
WebMock.disable_net_connect!(allow_localhost: true)

# Stubs the OpenStreetMap Nominatim search endpoint used by NominatimGeocoder.
module GeocoderStubs
  SEARCH_URL = %r{\Ahttps://nominatim\.openstreetmap\.org/search}

  def stub_geocoder_location(address, latitude, longitude)
    stub_request(:get, SEARCH_URL)
      .with(query: hash_including("q" => address))
      .to_return(nominatim_response([ { address:, latitude:, longitude: } ]))
  end

  def stub_geocoder_not_found(address = nil)
    request = stub_request(:get, SEARCH_URL)
    request = request.with(query: hash_including("q" => address)) if address
    request.to_return(nominatim_response([]))
  end

  def stub_geocoder_unavailable
    stub_request(:get, SEARCH_URL).to_timeout
  end

  private

  # Nominatim returns a JSON array of places, with coordinates as strings.
  def nominatim_response(places)
    body = places.map do |place|
      { lat: place[:latitude].to_s, lon: place[:longitude].to_s, display_name: place[:address] }
    end
    { status: 200, headers: { "Content-Type" => "application/json" }, body: body.to_json }
  end
end

World(GeocoderStubs)

# Every scenario starts with the geocoder finding nothing except the default
# test address, so features that create events never make a real request.
# Later stubs take precedence, so scenarios can add or override addresses.
Before do
  stub_geocoder_not_found
  stub_geocoder_location(EventHelpers::DEFAULT_LOCATION, 40.7295, -73.9972)
end
