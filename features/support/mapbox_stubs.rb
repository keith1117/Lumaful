require "webmock/cucumber"

# No scenario may reach the real Mapbox API. Capybara's in-process driver
# doesn't use the network, and localhost stays allowed for browser drivers.
WebMock.disable_net_connect!(allow_localhost: true)

# Scenarios use a fake access token so the geocoder makes its (stubbed) request.
ENV["MAPBOX_ACCESS_TOKEN"] = "test-token"

# Stubs the Mapbox Geocoding v6 forward endpoint used by MapboxGeocoder.
module MapboxStubs
  FORWARD_GEOCODE_URL = %r{\Ahttps://api\.mapbox\.com/search/geocode/v6/forward}

  def stub_mapbox_location(address, latitude, longitude)
    stub_request(:get, FORWARD_GEOCODE_URL)
      .with(query: hash_including("q" => address))
      .to_return(status: 200, headers: { "Content-Type" => "application/json" },
                 body: mapbox_feature_collection([ { address:, latitude:, longitude: } ]))
  end

  def stub_mapbox_not_found(address = nil)
    request = stub_request(:get, FORWARD_GEOCODE_URL)
    request = request.with(query: hash_including("q" => address)) if address
    request.to_return(status: 200, headers: { "Content-Type" => "application/json" },
                      body: mapbox_feature_collection([]))
  end

  def stub_mapbox_unavailable
    stub_request(:get, FORWARD_GEOCODE_URL).to_timeout
  end

  private

  def mapbox_feature_collection(places)
    features = places.map do |place|
      {
        type: "Feature",
        geometry: { type: "Point", coordinates: [ place[:longitude], place[:latitude] ] },
        properties: { full_address: place[:address],
                      coordinates: { latitude: place[:latitude], longitude: place[:longitude] } }
      }
    end
    { type: "FeatureCollection", features: features }.to_json
  end
end

World(MapboxStubs)

# Every scenario starts with Mapbox finding nothing except the default test
# address, so features that create events never make a real request. Later
# stubs take precedence, so scenarios can add or override addresses.
Before do
  stub_mapbox_not_found
  stub_mapbox_location(EventHelpers::DEFAULT_LOCATION, 40.7295, -73.9972)
end
