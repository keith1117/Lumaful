Before("@registration") do
  @registration_start_count = User.count
end

Given("an account exists for {string}") do |email|
  bdd_user(email)
  @registration_start_count = User.count
end

Given("a public event {string} exists") do |title|
  bdd_create_event(title)
  @registration_start_count = User.count
end

# School-only events belong to a school's community (see school verification).
Given("a school-restricted event {string} exists") do |title|
  school = School.find_or_create_by!(name: "Example University")
  community = Community.find_or_create_by!(name: "Example University Community", school: school)
  bdd_create_event(title, visibility: :school_only, community: community)
  @registration_start_count = User.count
end

When("I submit these registration details:") do |table|
  bdd_fill_registration(table.rows_hash)
  click_button "Sign up"
end

When("I fill in valid registration details") do
  bdd_fill_registration(bdd_registration_values)
end

When("I clear the registration field {string}") do |field|
  fill_in field, with: ""
end

# Named "click" rather than "press" so it does not collide with the generic
# web_steps.rb from the event-creation branch. Content checks reuse the shared
# `I see {string}` step on main.
When("I click {string}") do |button|
  click_button button
end

Then("exactly {int} account should exist for {string}") do |count, email|
  expect(User.where("LOWER(TRIM(email)) = ?", email.strip.downcase).count).to eq(count)
end

Then("no new account should have been created") do
  expect(User.count).to eq(@registration_start_count)
end

Then("the account {string} should have the User role and Free plan") do |email|
  user = User.find_by!(email: email)
  expect(user.role).to eq("user")
  expect(user.plan.name.downcase).to eq("free")
end

Then("the stored password for {string} should be encrypted") do |email|
  user = User.find_by!(email: email)
  expect(user.encrypted_password).to be_present
  expect(user.encrypted_password).not_to eq(AccountBddHelpers::BDD_PASSWORD)
  expect(user.valid_password?(AccountBddHelpers::BDD_PASSWORD)).to be(true)
end

Then("the registration form should retain {string} and {string}") do |name, email|
  expect(page).to have_field("Name", with: name)
  expect(page).to have_field("Email", with: email)
end

When("I register and sign out as {string}") do |email|
  bdd_fill_registration(bdd_registration_values.merge("Email" => email))
  click_button "Sign up"
  expect(page).to have_content("Welcome! You have signed up successfully.")
  click_link_or_button "Sign out"
end

When("I sign in as {string} with password {string}") do |email, password|
  bdd_sign_in(email, password)
end

When("I open the event {string}") do |title|
  visit event_path(bdd_event(title))
end

Then("{string} should have a Going RSVP for {string}") do |email, title|
  rsvp = bdd_rsvp(title, email)
  expect(rsvp.read_attribute_before_type_cast(:status)).to eq(AccountBddHelpers::RSVP_STATUSES.fetch("Going"))
end

# Any page behind sign-in works here. The interests page is one that exists on main.
When("I visit a page that requires signing in") do
  visit edit_interests_path
end

Then("I should be on the sign-in page") do
  expect(page).to have_current_path("/users/sign_in", ignore_query: true)
  expect(page).to have_field("Password")
end

Then("the account {string} should not have verified school affiliation") do |email|
  expect(User.find_by!(email: email).school_verified_at).to be_nil
end

Then("I should not be offered a {string} button") do |label|
  expect(page).not_to have_button(label)
end

Then("the event {string} should have no RSVPs") do |title|
  expect(bdd_event(title).event_rsvps.count).to eq(0)
end

When("I enter {string} in the registration field {string}") do |value, field|
  fill_in field, with: value
end
