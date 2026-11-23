# Steps for features/event_location_map_view.feature. Maps are drawn by a
# Stimulus controller, so these steps check the map containers and their
# data attributes rather than the rendered Mapbox canvas.

EVENT_MAP_SELECTOR = %([data-controller~="map"][data-map-latitude-value]).freeze
EVENTS_MAP_SELECTOR = %([data-controller~="map"][data-map-pins-value]).freeze
COORDINATE_TOLERANCE = 0.0001

# --- Mapbox ------------------------------------------------------------------

Given("Mapbox can locate these addresses:") do |table|
  table.hashes.each do |row|
    stub_mapbox_location(row["address"], row["latitude"].to_f, row["longitude"].to_f)
  end
end

Given("Mapbox cannot find {string}") do |address|
  stub_mapbox_not_found(address)
end

Given("Mapbox is unavailable") do
  stub_mapbox_unavailable
end

Then("Mapbox should not have been asked to geocode anything") do
  expect(a_request(:get, MapboxStubs::FORWARD_GEOCODE_URL)).not_to have_been_made
end

# --- Setting up events -------------------------------------------------------

Given("I have created a(n) {word} event {string} at {string}") do |visibility, title, address|
  create_hosted_event(current_user_record, title: title, visibility: visibility, location: address)
end

Given("I have created an event {string} that is online") do |title|
  create_hosted_event(current_user_record, title: title, online: true)
end

Given("I have created an event {string} that has been canceled") do |title|
  create_hosted_event(current_user_record, title: title).cancel!
end

# --- A single event's map and directions ---------------------------------------

Then("the event map should show a pin at {float}, {float}") do |latitude, longitude|
  map = find(EVENT_MAP_SELECTOR)
  expect(map["data-map-latitude-value"].to_f).to be_within(COORDINATE_TOLERANCE).of(latitude)
  expect(map["data-map-longitude-value"].to_f).to be_within(COORDINATE_TOLERANCE).of(longitude)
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
