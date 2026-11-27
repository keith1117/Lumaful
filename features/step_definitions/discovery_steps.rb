# Steps for features/event_discovery.feature. The sign-in, event setup and
# navigation steps at the top are shared with the User Interests and Attendee
# Matching features. The wording is specific to Lumaful so it does not clash
# with other team members' step definitions.
#
# The discovery page is EventsController#index. Results are rendered inside
# an element with the id "discovery-results", and each result title is a link.

# --- Signing in and setting up events ----------------------------------------

Given("I am signed in to Lumaful as {string}") do |name|
  discovery_sign_in(name)
end

Given("I am browsing Lumaful as a visitor") do
  Capybara.reset_session!
  @discovery_current_user = nil
end

Given("these Lumaful events exist:") do |table|
  table.hashes.each do |row|
    discovery_event(title: row.fetch("title"), category: row["category"],
              location: row.fetch("location", "Brooklyn"),
              visibility: row.fetch("visibility", "public"),
              days_from_now: row.fetch("days_from_now", 3), description: row["description"])
  end
end

# --- Actions -----------------------------------------------------------------

When("I open event discovery") do
  visit events_path
end

When("I open the event page for {string}") do |title|
  visit event_path(discovery_find_event(title))
end

When("I search discovery for {string}") do |query|
  fill_in "Search events", with: query
  click_button "Search"
end

When("I filter discovery by category {string}") do |category|
  select category, from: "Category"
  click_button "Search"
end

When("I filter discovery by location {string}") do |location|
  fill_in "Location", with: location
  click_button "Search"
end

When("I filter discovery by category {string} and location {string}") do |category, location|
  select category, from: "Category"
  fill_in "Location", with: location
  click_button "Search"
end

When("I search discovery for {string} with category {string} and location {string}") do |query, category, location|
  fill_in "Search events", with: query
  select category, from: "Category"
  fill_in "Location", with: location
  click_button "Search"
end

When("I clear the discovery filters") do
  click_link "Clear filters"
end

# --- Outcomes ----------------------------------------------------------------

Then("Lumaful should tell me {string}") do |message|
  page.assert_text(message)
end

Then("discovery should list only these events:") do |table|
  expected = table.raw.flatten
  within("#discovery-results") do
    expected.each { |title| assert_selector(:link, title) }
    (discovery_seeded_titles - expected).each { |title| assert_no_text(title) }
  end
end

Then("discovery should list no events") do
  within("#discovery-results") do
    discovery_seeded_titles.each { |title| assert_no_text(title) }
  end
end

Then("the discovery search box should still contain {string}") do |query|
  page.assert_selector(:field, "Search events", with: query)
end

# Falls back to the planned Devise path until sign-in exists, so the scenario
# still checks where the browser landed.
Then("I should be sent to the Lumaful sign-in page") do
  expected = discovery_sign_in_built? ? new_user_session_path : "/users/sign_in"
  page.assert_current_path(expected)
end

Then("I should not see the details of {string}") do |title|
  event = discovery_find_event(title)
  page.assert_no_text(event.title)
  page.assert_no_text(event.description) if event.respond_to?(:description) && event.description.present?
end
