require "webmock/rspec"

# Stubs the Mapbox Geocoding v6 forward endpoint, mirroring
# features/support/mapbox_stubs.rb so specs never reach the real API.
module MapboxHelpers
  FORWARD_GEOCODE_URL = %r{\Ahttps://api\.mapbox\.com/search/geocode/v6/forward}

  def stub_mapbox_location(address, latitude, longitude)
    stub_request(:get, FORWARD_GEOCODE_URL)
      .with(query: hash_including("q" => address))
      .to_return(mapbox_response([ { address:, latitude:, longitude: } ]))
  end

  def stub_mapbox_not_found(address = nil)
    request = stub_request(:get, FORWARD_GEOCODE_URL)
    request = request.with(query: hash_including("q" => address)) if address
    request.to_return(mapbox_response([]))
  end

  def stub_mapbox_unavailable
    stub_request(:get, FORWARD_GEOCODE_URL).to_timeout
  end

  def mapbox_geocode_request(address)
    a_request(:get, FORWARD_GEOCODE_URL).with(query: hash_including("q" => address))
  end

  private

  def mapbox_response(places)
    features = places.map do |place|
      { type: "Feature",
        geometry: { type: "Point", coordinates: [ place[:longitude], place[:latitude] ] },
        properties: { full_address: place[:address] } }
    end
    { status: 200, headers: { "Content-Type" => "application/json" },
      body: { type: "FeatureCollection", features: features }.to_json }
  end
end

RSpec.configure do |config|
  config.include MapboxHelpers

  # Saving an Event geocodes its address, so every spec starts with Mapbox
  # finding nothing. Specs stub specific addresses on top of this default.
  # Specs use a fake access token so the geocoder makes its (stubbed) request.
  config.before do
    allow(MapboxGeocoder).to receive(:access_token).and_return("test-token")
    stub_mapbox_not_found
  end
end
