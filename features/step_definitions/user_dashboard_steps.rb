Given("I sign in to view my dashboard") do
  @dashboard_user = bdd_account("Dashboard Member")
  visit new_user_session_path
  bdd_submit_sign_in(@dashboard_user)
end

Given("another member hosts {string} {int} days from now") do |title, day|
  dashboard_event(title, day: day)
end

Given("another member's event {string} ended {int} days ago") do |title, days|
  ended_at = days.days.ago
  visibility = Event.respond_to?(:visibilities) ? "public" : DashboardBddFixtures::VISIBILITIES.fetch("public")
  event = Event.new(
    title: title,
    user: dashboard_member("Morgan Host"),
    starts_at: ended_at - 2.hours,
    location: "Campus Center",
    visibility: visibility
  )
  event.ends_at = ended_at if event.has_attribute?(:ends_at)
  # This fixture represents an event that was scheduled before it took place.
  event.save!(validate: false)
end

Given("a different attendee responds {string} to {string}") do |response, title|
  @other_rsvp = dashboard_rsvp(title, response, user: dashboard_member("Casey Attendee"))
  @other_rsvp_status = @other_rsvp.status
end

When("I open my dashboard") do
  visit dashboard_path
end

Then("the dashboard sends me to sign in") do
  page.assert_current_path(new_user_session_path)
  page.assert_selector(:button, "Log in")
end

Then("Hosting lists {string}") do |title|
  within("#hosting-events") { page.assert_text(title) }
end

Then("Hosting lists {string} without an Edit Event link") do |title|
  event = Event.find_by!(title: title)
  within("#hosting-events [data-event-id='#{event.id}']") do
    page.assert_text(title)
    page.assert_no_selector(:link, "Edit Event", exact: true)
  end
end

Then("{string} says {string}") do |section, message|
  within("##{section.downcase}-events") { page.assert_text(message) }
end

When("I choose {string} for {string} under {string}") do |link, title, section|
  event = Event.find_by!(title: title)
  within("##{section.downcase}-events [data-event-id='#{event.id}']") { click_link link }
end

Then("I am editing {string}") do |title|
  page.assert_current_path(edit_event_path(Event.find_by!(title: title)))
end

Then("Attending shows {string} as {string}") do |title, response|
  event = Event.find_by!(title: title)
  within("#attending-events [data-event-id='#{event.id}']") do
    page.assert_text(title)
    page.assert_text(response)
  end
end

Then("Attending does not list {string}") do |title|
  within("#attending-events") { page.assert_no_text(title) }
end

Then("Attending lists these events in order:") do |table|
  within("#attending-events") do
    ids = all("[data-event-id]").map { |item| item["data-event-id"].to_i }
    assert_equal table.raw.flatten, ids.map { |id| Event.find(id).title }
  end
end

When("I change my response for {string} to {string}") do |title, response|
  event = Event.find_by!(title: title)
  page.assert_current_path(event_path(event))
  within("#rsvp_event_#{event.id}") { click_button response, exact: true }
end

Then("the other attendee's response is unchanged") do
  assert_equal @other_rsvp_status, @other_rsvp.reload.status
end
