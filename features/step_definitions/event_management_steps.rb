# Steps for features/event_creation_management.feature.

# --- Accounts and plans ------------------------------------------------------

Given("I am signed in as {string}") do |email|
  sign_in_through_ui(email)
end

When("I sign out") do
  click_link_or_button "Sign out"
end

Given("I am on the {word} plan") do |plan_name|
  plan = Plan.find_or_create_by!(name: plan_name)
  current_user_record.update!(plan: plan)
end

# --- Setting up events -------------------------------------------------------

Given("I have created a(n) {word} event {string}") do |visibility, title|
  create_hosted_event(current_user_record, title: title, visibility: visibility)
end

Given("{string} has created a(n) {word} event {string}") do |email, visibility, title|
  create_hosted_event(find_or_create_user(email), title: title, visibility: visibility)
end

Given("I have created an event {string} that ended {int} day(s) ago") do |title, days|
  ended_at = days.days.ago
  create_hosted_event(current_user_record, title: title,
                      starts_at: ended_at - 2.hours, ends_at: ended_at,
                      skip_validation: true)
end

Given("I already host {int} active event(s)") do |count|
  count.times do |i|
    create_hosted_event(current_user_record, title: "Active Event #{i + 1}",
                        starts_at: (i + 1).days.from_now)
  end
end

Given("{string} has RSVPed {string} to {string}") do |email, response, title|
  status = { "Going" => :going, "Maybe" => :maybe, "Can't Go" => :not_going }.fetch(response)
  EventRsvp.create!(event: event_titled(title), user: find_or_create_user(email), status: status)
end

# --- Navigation ------------------------------------------------------------

When("I go to the event page for {string}") do |title|
  visit path_to(%(the event page for "#{title}"))
end

When("I go to the edit page for {string}") do |title|
  visit path_to(%(the edit page for "#{title}"))
end

Then("I should be on the event page for {string}") do |title|
  expect(page).to have_current_path(path_to(%(the event page for "#{title}")))
end

# --- Filling in the event form -----------------------------------------------

When("I fill in {string} with a time {int} day(s) from now") do |field, days|
  fill_in field, with: datetime_field_value(days.days.from_now)
end

When("I fill in {string} with a time {int} day(s) ago") do |field, days|
  fill_in field, with: datetime_field_value(days.days.ago)
end

When("I fill in the event form with valid details") do
  fill_in_valid_event_form("Untitled Test Event")
end

When("I fill in the event form with valid details for {string}") do |title|
  fill_in_valid_event_form(title)
end

When("I submit a valid event creation request for {string}") do |title|
  starts_at = 3.days.from_now
  page.driver.submit :post, events_path, {
    event: {
      title: title, location: EventHelpers::DEFAULT_LOCATION, visibility: "public",
      starts_at: datetime_field_value(starts_at), ends_at: datetime_field_value(starts_at + 2.hours)
    }
  }
end

# --- Canceling -------------------------------------------------------------

# Sends the cancel request without using the page's button, the way a user
# could by crafting the request themselves.
When("I send a cancel request for {string}") do |title|
  page.driver.submit :patch, cancel_event_path(event_titled(title)), {}
end

# --- Outcomes ----------------------------------------------------------------

Then("{string} should be the host of {string}") do |email, title|
  expect(event_titled(title).user_id).to eq(User.find_by!(email: email).id)
end

Then("no event should have been created") do
  expect(Event.count).to eq(@event_count_at_start)
end

Then("I should still host {int} event(s)") do |count|
  expect(Event.where(user_id: current_user_record.id).count).to eq(count)
end

Then("{string} should still have {int} RSVP(s)") do |title, count|
  expect(event_titled(title).event_rsvps.count).to eq(count)
end

Then("the event {string} should be unchanged") do |title|
  expect(event_titled(title).attributes.except("updated_at")).to eq(event_snapshot(title))
end

Then("the event {string} should be canceled, not deleted") do |title|
  event = event_titled(title)
  expect(event).to be_canceled
  expect(event.canceled_at).to be_present
end

Then("the event {string} should not be canceled") do |title|
  expect(event_titled(title)).not_to be_canceled
end

# --- Event graphics ----------------------------------------------------------

# Active Storage URLs end with the original file name.
Then("I should see the event graphic {string}") do |file_name|
  expect(page).to have_css(%(img[src$="/#{file_name}"]))
end

Then("I should see the placeholder event graphic") do
  expect(page).to have_css(%(img[src*="event-placeholder"]))
end

Then("the card for {string} should show the graphic {string}") do |title, file_name|
  within("##{ActionView::RecordIdentifier.dom_id(event_titled(title))}") do
    expect(page).to have_css(%(img[src$="/#{file_name}"]))
  end
end

Then("the card for {string} should show the placeholder graphic") do |title|
  within("##{ActionView::RecordIdentifier.dom_id(event_titled(title))}") do
    expect(page).to have_css(%(img[src*="event-placeholder"]))
  end
end
