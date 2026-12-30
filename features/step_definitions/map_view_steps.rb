# Steps for features/event_location_map_view.feature. Maps are drawn by a
# Stimulus controller, so these steps check the map containers and their
# data attributes rather than the rendered Mapbox canvas.

EVENT_MAP_SELECTOR = %([data-controller~="map"][data-map-latitude-value]).freeze
EVENTS_MAP_SELECTOR = %([data-controller~="map"][data-map-pins-value]).freeze
COORDINATE_TOLERANCE = 0.0001
MAP_VISIBILITIES = { "public" => 0, "private" => 1, "school_only" => 2 }.freeze

# --- Geocoding ---------------------------------------------------------------

Given("the geocoder can locate these addresses:") do |table|
  table.hashes.each do |row|
    stub_geocoder_location(row["address"], row["latitude"].to_f, row["longitude"].to_f)
  end
end

Given("the geocoder cannot find {string}") do |address|
  stub_geocoder_not_found(address)
end

Given("the geocoder is unavailable") do
  stub_geocoder_unavailable
end

Then("the geocoder should not have been asked to geocode anything") do
  expect(a_request(:get, GeocoderStubs::SEARCH_URL)).not_to have_been_made
end

Then("the geocoder should have been asked to geocode {string}") do |address|
  request = a_request(:get, GeocoderStubs::SEARCH_URL).with(query: hash_including("q" => address))
  expect(request).to have_been_made.once
end

# --- Setting up events -------------------------------------------------------

Given("I am signed in to manage event maps as {string}") do |email|
  if Rails.application.routes.url_helpers.respond_to?(:new_user_session_path)
    sign_in_through_ui(email)
  else
    @current_user = find_or_create_user(email)
    page.driver.header("X-Dashboard-Bdd-Member", @current_user.id.to_s)
  end
end

When("I switch to the map as a visitor") do
  Capybara.reset_sessions!
end

def create_map_event(title, visibility: "public", **attributes)
  visibility_name = visibility.tr("-", "_")
  visibility_value = Event.respond_to?(:visibilities) ? visibility_name : MAP_VISIBILITIES.fetch(visibility_name)
  create_hosted_event(current_user_record, title: title, visibility: visibility_value, **attributes)
end

Given("I have created a(n) {word} event {string} at {string}") do |visibility, title, address|
  create_map_event(title, visibility: visibility, location: address)
end

Given("I have created a(n) {word} event {string} with map coordinates {float}, {float}") do |visibility, title, lat, lng|
  event = create_map_event(title, visibility: visibility)
  event.update_columns(latitude: lat, longitude: lng)
end

Given("I have created an event {string} that is online") do |title|
  create_map_event(title, online: true)
end

Given("I have created an in-person event {string} without venue details") do |title|
  event = create_map_event(title)
  event.update_columns(location: nil, latitude: nil, longitude: nil)
end

Given("I have created a canceled event {string} with map coordinates") do |title|
  status = Event.respond_to?(:statuses) ? :canceled : 1
  event = create_map_event(title, status: status, canceled_at: Time.current)
  event.update_columns(latitude: 40.7295, longitude: -73.9972)
end

Given("I have created a past event {string} with map coordinates") do |title|
  ends_at = 2.days.ago
  event = create_map_event(title, starts_at: ends_at - 2.hours, ends_at: ends_at, skip_validation: true)
  event.update_columns(latitude: 40.7290, longitude: -73.9985)
end

When("I fill in the map event form with valid details for {string}") do |title|
  fill_in_valid_event_form(title, allow_scaffold: true)
end

# --- A single event's map and directions ---------------------------------------

Then("the event map should show a pin at {float}, {float}") do |latitude, longitude|
  map = find(EVENT_MAP_SELECTOR)
  expect(map["data-map-latitude-value"].to_f).to be_within(COORDINATE_TOLERANCE).of(latitude)
  expect(map["data-map-longitude-value"].to_f).to be_within(COORDINATE_TOLERANCE).of(longitude)
end

Then("the saved coordinates for {string} should be {float}, {float}") do |title, latitude, longitude|
  event = event_titled(title)
  expect(event.latitude).to be_within(COORDINATE_TOLERANCE).of(latitude)
  expect(event.longitude).to be_within(COORDINATE_TOLERANCE).of(longitude)
end

Then("I should not see an event map") do
  expect(page).to have_no_css(EVENT_MAP_SELECTOR)
end

Then("the {string} link should open directions to {float}, {float} in a new tab") do |label, latitude, longitude|
  destination = directions_destination(find_link(label))
  link_latitude, link_longitude = destination.split(",").map(&:to_f)
  expect(link_latitude).to be_within(COORDINATE_TOLERANCE).of(latitude)
  expect(link_longitude).to be_within(COORDINATE_TOLERANCE).of(longitude)
end

Then("the {string} link should open directions to {string} in a new tab") do |label, address|
  expect(directions_destination(find_link(label))).to eq(address)
end

# Checks that +link+ opens Google Maps directions in a new tab and returns
# its destination parameter.
def directions_destination(link)
  expect(link[:target]).to eq("_blank")
  expect(link[:rel].to_s.split).to include("noopener")

  uri = URI.parse(link[:href])
  expect("#{uri.host}#{uri.path}").to eq("www.google.com/maps/dir/")
  params = Rack::Utils.parse_query(uri.query)
  expect(params["api"]).to eq("1")
  params.fetch("destination")
end

# --- The events page map -----------------------------------------------------

def events_map_pins
  JSON.parse(find(EVENTS_MAP_SELECTOR)["data-map-pins-value"])
end

Then("the events map should have {int} pin(s)") do |count|
  expect(events_map_pins.size).to eq(count)
end

Then("the events map should have a pin for {string} with its date and a link to its page") do |title|
  pin = events_map_pins.find { |p| p["title"] == title }
  expect(pin).not_to be_nil, "No pin titled #{title.inspect} on the events map"
  expect(pin["date"]).to be_present
  expect(pin["url"]).to eq(event_path(event_titled(title)))
end

Then("I should not see the events map") do
  expect(page).to have_no_css(EVENTS_MAP_SELECTOR)
end
