Given("I sign in as a {word} member") do |plan|
  @dashboard_user = dashboard_member("Avery Member")
  DashboardBddFixtures.member_states[@dashboard_user.id] = { premium: plan == "Premium" }
  page.driver.header("X-Dashboard-Bdd-Member", @dashboard_user.id.to_s)
end

Given("I host {string}") do |title|
  dashboard_event(title, owner: @dashboard_user)
end

Given("another member hosts {string}") do |title|
  dashboard_event(title)
end

Given("I respond {string} to {string}") do |response, title|
  dashboard_rsvp(title, response, user: @dashboard_user)
end

When("I visit the event details for {string}") do |title|
  visit event_path(Event.find_by!(title: title))
end

Then("I see {string}") do |message|
  page.assert_text(message)
end

Then("I do not see {string}") do |message|
  page.assert_no_text(message)
end

Then("the request is denied") do
  assert [ 403, 404 ].include?(page.status_code), "Expected access denial, received HTTP #{page.status_code}"
end
