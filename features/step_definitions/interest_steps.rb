# Step definitions for features/user_interests.feature.
#
# A student manages their interests at /profile/interests. Each preset
# interest is a checkbox labelled with its name, and a text field labelled
# "Add your own interest" adds a custom one. The user's profile page lists
# their interests inside #user-interests, and discovery shows recommendations
# inside #recommended-events.

DISCOVERY_INTERESTS_PATH = "/profile/interests".freeze

# Replaces a user's interests. Interest and UserInterest are new models from
# docs/user_interests.md. Attendee Matching also uses this helper and the two
# "interested in" steps below.
def discovery_give_interests(user, names)
  user.interests = names.map { |name| Interest.find_or_create_by!(name: name) }
end

# --- Setting up interests ----------------------------------------------------

Given("{string} is interested in {string}") do |name, interests|
  discovery_give_interests(discovery_user(name), discovery_list(interests))
end

Given("I am interested in {string}") do |interests|
  discovery_give_interests(discovery_current_user, discovery_list(interests))
end

# --- Actions -----------------------------------------------------------------

When("I open my interests page") do
  visit DISCOVERY_INTERESTS_PATH
end

When("I tick the interests {string}") do |interests|
  discovery_list(interests).each { |name| check name }
end

When("I untick the interests {string}") do |interests|
  discovery_list(interests).each { |name| uncheck name }
end

When("I add the custom interest {string}") do |name|
  fill_in "Add your own interest", with: name
end

When("I save my interests") do
  click_button "Save interests"
end

# Sends the update without the form, the way a student could by crafting the
# request themselves.
When("I try to replace the interests of {string} with {string}") do |name, interests|
  page.driver.submit :patch, DISCOVERY_INTERESTS_PATH,
                     { user_id: discovery_user(name).id, interest_names: discovery_list(interests) }
end

Then("my profile should list exactly the interests {string}") do |interests|
  expected = discovery_list(interests)
  visit user_path(discovery_current_user)
  within("#user-interests") do
    expected.each { |name| assert_selector("li", text: name, exact_text: true, count: 1) }
    assert_selector("li", count: expected.size)
  end
end

Then("{string} should have no interests") do |name|
  interests = discovery_user(name).reload.interests
  raise "Expected #{name} to have no interests, found #{interests.map(&:name)}" if interests.any?
end

Then("{string} should still be interested in exactly {string}") do |name, interests|
  actual = discovery_user(name).reload.interests.map(&:name).sort
  expected = discovery_list(interests).sort
  raise "Expected #{name} to be interested in #{expected}, found #{actual}" unless actual == expected
end

Then("my recommended events should be exactly:") do |table|
  expected = table.raw.flatten
  within("#recommended-events") do
    expected.each { |title| assert_selector(:link, title) }
    (discovery_seeded_titles - expected).each { |title| assert_no_text(title) }
  end
end

Then("my recommended events should be empty") do
  within("#recommended-events") do
    discovery_seeded_titles.each { |title| assert_no_text(title) }
  end
end

Then("I should not see a recommended events section") do
  page.assert_no_selector("#recommended-events")
end
