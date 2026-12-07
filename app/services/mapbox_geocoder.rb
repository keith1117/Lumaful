require "net/http"

# Turns an address into coordinates with the Mapbox Geocoding v6 forward API.
# Never raises for network or API problems: callers get a Result whose status
# is :found, :not_found or :error, so an event can always be saved. Without an
# access token (MAPBOX_ACCESS_TOKEN) it reports :error and makes no request.
class MapboxGeocoder
  ENDPOINT = "https://api.mapbox.com/search/geocode/v6/forward".freeze
  TIMEOUT_SECONDS = 3
  NETWORK_ERRORS = [ Timeout::Error, SocketError, SystemCallError, OpenSSL::SSL::SSLError, Net::HTTPBadResponse ].freeze

  Result = Data.define(:status, :latitude, :longitude, :place_name) do
    def found? = status == :found
  end

  def self.geocode(address) = new.geocode(address)

  def self.access_token
    ENV["MAPBOX_ACCESS_TOKEN"].presence || Rails.application.credentials.dig(:mapbox, :access_token)
  end

  def initialize(access_token: self.class.access_token)
    @access_token = access_token
  end

  def geocode(address)
    return result(:not_found) if address.blank?
    return result(:error) unless configured?

    response = request(address)
    return result(:error) unless response.is_a?(Net::HTTPSuccess)

    feature = JSON.parse(response.body).fetch("features", []).first
    return result(:not_found) unless feature

    longitude, latitude = feature.dig("geometry", "coordinates")
    place_name = feature.dig("properties", "full_address") || feature.dig("properties", "name")
    result(:found, latitude, longitude, place_name)
  rescue *NETWORK_ERRORS, JSON::ParserError
    result(:error)
  end

  def configured?
    @access_token.present?
  end

  private

  def request(address)
    uri = URI(ENDPOINT)
    uri.query = URI.encode_www_form(q: address, limit: 1, autocomplete: false, access_token: @access_token)
    Net::HTTP.start(uri.host, uri.port, use_ssl: true,
                    open_timeout: TIMEOUT_SECONDS, read_timeout: TIMEOUT_SECONDS) do |http|
      http.get(uri.request_uri)
    end
  end

  def result(status, latitude = nil, longitude = nil, place_name = nil)
    Result.new(status:, latitude:, longitude:, place_name:)
  end
end
