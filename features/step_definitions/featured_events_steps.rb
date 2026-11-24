When("I edit {string}") do |title|
  visit edit_event_path(Event.find_by!(title: title))
end

Then("I am redirected from the edit page for {string}") do |title|
  page.assert_no_current_path(edit_event_path(Event.find_by!(title: title)), ignore_query: true)
end

Then("I cannot submit an event update") do
  page.assert_no_selector(:button, "Update Event")
end

When("I save it as Featured") do
  check "Featured"
  click_button "Update Event"
end

Then("I see the Featured badge") do
  page.assert_selector("[data-featured-badge]", text: "Featured", exact_text: true)
end

Then("I cannot select Featured") do
  page.assert_no_selector(:field, "Featured")
end

Given("discovery has these events:") do |table|
  @discovery_events = table.hashes.to_h do |row|
    event = dashboard_event(row.fetch("title"), day: row.fetch("day").to_i, hour: row.fetch("hour").to_i,
                        visibility: row.fetch("visibility"), featured: row.fetch("featured") == "yes")
    [ "event_#{event.id}", event.title ]
  end
end

When("I visit discovery for the date {int} days from now") do |day|
  visit events_path(date: (Date.current + day).iso8601)
end

Then("discovery lists these events in order:") do |table|
  actual = all("#events [id^='event_']").filter_map { |card| @discovery_events[card[:id]] }
  assert_equal table.raw.flatten, actual, "Discovery returned a different set or order of events"
end

Then("discovery shows no events and says {string}") do |message|
  @discovery_events.each_key { |id| page.assert_no_selector("##{id}") }
  page.assert_text(message)
end
