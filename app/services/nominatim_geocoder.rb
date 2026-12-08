require "net/http"

# Turns an address into coordinates with OpenStreetMap's Nominatim search API.
# Nominatim's results may be stored (ODbL, with OpenStreetMap attribution),
# unlike Mapbox's free temporary geocoding. Its usage policy asks for at most
# one request per second and a User-Agent that identifies the app; we only
# geocode when a host saves a new address, which stays well under that.
# Never raises for network or API problems: callers get a Result whose status
# is :found, :not_found or :error, so an event can always be saved.
class NominatimGeocoder
  ENDPOINT = "https://nominatim.openstreetmap.org/search".freeze
  USER_AGENT = "Lumaful event maps (https://github.com/keith1117/Lumaful)".freeze
  TIMEOUT_SECONDS = 3
  NETWORK_ERRORS = [ Timeout::Error, SocketError, SystemCallError, OpenSSL::SSL::SSLError, Net::HTTPBadResponse ].freeze

  Result = Data.define(:status, :latitude, :longitude, :place_name) do
    def found? = status == :found
  end

  def self.geocode(address) = new.geocode(address)

  def geocode(address)
    return result(:not_found) if address.blank?

    response = request(address)
    return result(:error) unless response.is_a?(Net::HTTPSuccess)

    places = JSON.parse(response.body)
    return result(:error) unless places.is_a?(Array)
    return result(:not_found) if places.empty?

    place = places.first
    result(:found, Float(place["lat"]), Float(place["lon"]), place["display_name"])
  rescue *NETWORK_ERRORS, JSON::ParserError, ArgumentError, TypeError
    result(:error)
  end

  private

  def request(address)
    uri = URI(ENDPOINT)
    uri.query = URI.encode_www_form(q: address, format: "jsonv2", limit: 1)
    Net::HTTP.start(uri.host, uri.port, use_ssl: true,
                    open_timeout: TIMEOUT_SECONDS, read_timeout: TIMEOUT_SECONDS) do |http|
      http.get(uri.request_uri, "User-Agent" => USER_AGENT)
    end
  end

  def result(status, latitude = nil, longitude = nil, place_name = nil)
    Result.new(status:, latitude:, longitude:, place_name:)
  end
end
