Given("another member hosts {string} {int} days from now") do |title, day|
  dashboard_event(title, day: day)
end

Given("a different attendee responds {string} to {string}") do |response, title|
  @other_rsvp = dashboard_rsvp(title, response, user: dashboard_member("Casey Attendee"))
end

When("I open my dashboard") do
  visit "/dashboard"
end

Then("the dashboard sends me to sign in") do
  page.assert_current_path("/users/sign_in")
  page.assert_text("Sign in")
end

Then("Hosting lists {string}") do |title|
  within("#hosting-events") { page.assert_text(title) }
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
  rsvp = EventRsvp.find_by!(event: event, user: @dashboard_user)
  page.assert_current_path(edit_event_rsvp_path(rsvp))
  select response, from: "Status"
  click_button "Update Event rsvp"
end

When("I open the other attendee’s RSVP editor") do
  visit edit_event_rsvp_path(@other_rsvp)
end
