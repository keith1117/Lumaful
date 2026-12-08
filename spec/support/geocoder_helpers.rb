require "webmock/rspec"

# Stubs the OpenStreetMap Nominatim search endpoint used by NominatimGeocoder,
# mirroring features/support/geocoder_stubs.rb so specs never reach the real API.
module GeocoderHelpers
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

  def geocode_request(address = nil)
    request = a_request(:get, SEARCH_URL)
    address ? request.with(query: hash_including("q" => address)) : request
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

RSpec.configure do |config|
  config.include GeocoderHelpers

  # Saving an Event geocodes its address, so every spec starts with the
  # geocoder finding nothing. Specs stub specific addresses on top of this.
  config.before { stub_geocoder_not_found }
end
