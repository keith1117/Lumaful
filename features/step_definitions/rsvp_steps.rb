# Steps for features/event_registration_rsvps.feature. Event setup, sign-in
# and navigation steps are shared with the event management feature.

RSVP_BUTTON_LABELS = [ "Going", "Maybe", "Can't Go" ].freeze
RSVP_STATUS_PARAMS = { "Going" => "going", "Maybe" => "maybe", "Can't Go" => "not_going" }.freeze

# --- Setting up events and RSVPs ---------------------------------------------

Given("{string} has created a public event {string} that started {int} hour(s) ago") do |email, title, hours|
  started_at = hours.hours.ago
  create_hosted_event(find_or_create_user(email), title: title,
                      starts_at: started_at, ends_at: started_at + 3.hours,
                      skip_validation: true)
end

Given("{string} has created a school-only event {string} for {string}") do |email, title, school_name|
  school = School.find_or_create_by!(name: school_name)
  community = Community.find_or_create_by!(name: "#{school_name} Community", school: school)
  create_hosted_event(find_or_create_user(email), title: title, visibility: "school_only", community: community)
end

Given("the event {string} has been canceled") do |title|
  event_titled(title).cancel!
end

Given("I have RSVPed {string} to {string}") do |response, title|
  EventRsvp.create!(event: event_titled(title), user: current_user_record,
                    status: EventRsvp.response_status(RSVP_STATUS_PARAMS.fetch(response)))
end

Given("I am not school-verified") do
  current_user_record.update!(verified_school_id: nil, school_verified_at: nil)
end

Given("I am school-verified at {string}") do |school_name|
  school = School.find_or_create_by!(name: school_name)
  current_user_record.update!(verified_school_id: school.id, school_verified_at: Time.current)
end

Given("I am school-verified at {string} and in its community") do |school_name|
  step %(I am school-verified at "#{school_name}")
  Community.where(school: School.find_by!(name: school_name)).find_each do |community|
    CommunityMembership.find_or_create_by!(user: current_user_record, community: community)
                       .update!(status: "active")
  end
end

# --- Actions -----------------------------------------------------------------

# Sends the RSVP request without using the page's buttons, the way a user
# could by crafting the request themselves.
When("I send a {string} RSVP request for {string}") do |response, title|
  page.driver.submit :put, event_attendance_path(event_titled(title)),
                     { status: RSVP_STATUS_PARAMS.fetch(response) }
  @last_response_status = page.status_code
end

# --- Outcomes ----------------------------------------------------------------

Then("the {string} button should be highlighted") do |label|
  expect(page).to have_css(%(button[aria-pressed="true"]), exact_text: label)
end

Then("I should not see the RSVP buttons") do
  RSVP_BUTTON_LABELS.each { |label| expect(page).to have_no_button(label) }
end

Then("the RSVP buttons should be disabled") do
  RSVP_BUTTON_LABELS.each { |label| expect(page).to have_button(label, disabled: true) }
end

Then("I should be asked to sign in") do
  expect(page).to have_current_path("/users/sign_in", ignore_query: true)
end

Then("I should get a {string} response") do |status|
  expect(@last_response_status).to eq(Rack::Utils.status_code(status.parameterize(separator: "_").to_sym))
end

Then("I should have {int} RSVP(s) for {string}") do |count, title|
  expect(EventRsvp.where(user_id: current_user_record.id, event: event_titled(title)).count).to eq(count)
end

Then("no RSVPs should exist for {string}") do |title|
  expect(event_titled(title).event_rsvps.count).to eq(0)
end
