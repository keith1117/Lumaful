# Step definitions for features/attendee_matching.feature.
#
# The "Find a buddy" panel is rendered on the event page inside #buddy-check.
# Buddy matches for an event are listed at /events/:event_id/buddies inside
# #buddy-matches, one <li> per attendee, and accepted buddies are listed
# inside #my-buddies.

DISCOVERY_RSVP_STATUSES = { "Going" => 0, "Maybe" => 1, "Can't Go" => 2 }.freeze

def discovery_rsvp(user, title, label = "Going")
  status =
    if EventRsvp.respond_to?(:statuses)
      label.parameterize(separator: "_").sub("can_t", "not")
    else
      DISCOVERY_RSVP_STATUSES.fetch(label)
    end
  EventRsvp.create!(user: user, event: discovery_find_event(title), status: status)
end

# `open_to_buddies` is a new EventRsvp attribute from docs/attendee_matching.md.
def discovery_open_to_buddies(user, title)
  EventRsvp.find_by!(user: user, event: discovery_find_event(title)).update!(open_to_buddies: true)
end

def discovery_buddies_path(title)
  "/events/#{discovery_find_event(title).id}/buddies"
end

def discovery_buddy_match_row(name)
  find("#buddy-matches li", text: name)
end

# --- Setting up attendees and requests ---------------------------------------

Given("I have RSVPed {string} to the Lumaful event {string}") do |response, title|
  discovery_rsvp(discovery_current_user, title, response)
end

Given("I have joined buddy matching for {string}") do |title|
  discovery_open_to_buddies(discovery_current_user, title)
end

Given("{string} is going to {string} and open to buddies") do |name, title|
  discovery_rsvp(discovery_user(name), title, "Going")
  discovery_open_to_buddies(discovery_user(name), title)
end

Given("these attendees are going to {string}:") do |title, table|
  table.hashes.each do |row|
    attendee = discovery_user(row.fetch("name"))
    discovery_give_interests(attendee, discovery_list(row.fetch("interests")))
    discovery_rsvp(attendee, title, "Going")
    discovery_open_to_buddies(attendee, title) if row.fetch("open to buddies") == "yes"
  end
end

# BuddyRequest is a new model from docs/attendee_matching.md.
Given("I have already sent {string} a buddy request for {string}") do |name, title|
  BuddyRequest.create!(sender: discovery_current_user, receiver: discovery_user(name),
                       event: discovery_find_event(title), status: "pending")
end

Given("{string} has accepted my buddy request for {string}") do |name, title|
  BuddyRequest.create!(sender: discovery_current_user, receiver: discovery_user(name),
                       event: discovery_find_event(title), status: "accepted")
end

# --- Actions -----------------------------------------------------------------

When("I press the buddy button {string}") do |label|
  within("#buddy-check") { click_button label }
end

When("I open the buddy matches for {string}") do |title|
  visit discovery_buddies_path(title)
end

When("I send a buddy request to {string}") do |name|
  within(discovery_buddy_match_row(name)) { click_button "Send buddy request" }
end

When("I accept the buddy request from {string}") do |name|
  within("#buddy-requests li", text: name) { click_button "Accept" }
end

When("I decline the buddy request from {string}") do |name|
  within("#buddy-requests li", text: name) { click_button "Decline" }
end

# --- Outcomes ----------------------------------------------------------------

Then("I should see the buddy button {string}") do |label|
  within("#buddy-check") { assert_selector(:button, label) }
end

Then("I should not see the buddy button {string}") do |label|
  page.assert_no_selector(:button, label)
end

Then("the buddy matches should be, in order:") do |table|
  expected = table.raw
  rows = all("#buddy-matches li", count: expected.size)
  expected.each_with_index do |(name, shared), index|
    rows[index].assert_text(name)
    rows[index].assert_text(shared)
  end
end

Then("I should not see any of these attendees: {string}") do |names|
  discovery_list(names).each { |name| page.assert_no_text(name) }
end

Then("{string} should not see {string} in the buddy matches for {string}") do |viewer, name, title|
  discovery_sign_in(viewer)
  visit discovery_buddies_path(title)
  within("#buddy-matches") { assert_no_text(name) }
end

Then("the buddy match {string} should show {string}") do |name, status|
  discovery_buddy_match_row(name).assert_text(status)
end

Then("I should not be able to send a buddy request to {string}") do |name|
  find("#buddy-matches").all("li", text: name).each do |row|
    row.assert_no_selector(:button, "Send buddy request")
  end
end

Then("my buddies should include {string}") do |name|
  within("#my-buddies") { assert_text(name) }
end

Then("my buddies should not include {string}") do |name|
  within("#my-buddies") { assert_no_text(name) }
end
