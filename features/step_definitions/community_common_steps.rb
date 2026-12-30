Given("I am signed in to my Lumaful account as {string}") do |name|
  sign_in_lumaful_member bdd_account(name)
end

Given("I am visiting without signing in") do
  bdd_sign_out
end

Given("the current time is {string} in New York") do |time|
  travel_to bdd_time(time)
end

Given("there is a public Lumaful event called {string}") do |title|
  lumaful_bdd_event(title)
end

When("I open the details URL for {string} directly") do |title|
  visit event_path(Event.find_by!(title: title))
end

Then("the page should show {string}") do |text|
  expect(page).to have_text(text)
end

Then("the page should not show {string}") do |text|
  expect(page).to have_no_text(text)
end

Then("I should be on the login page") do
  expect(page).to have_current_path(bdd_login_path, ignore_query: true)
  expect(page).to have_field("Email")
end

Then("the response status should be {int}") do |status|
  expect(page.status_code).to eq(status)
end

Then("the response should show no restricted event details") do
  bdd_expect_hidden(page, @bdd_restricted_event)
end

Then("I should see the details page for {string}") do |title|
  event = Event.find_by!(title: title)
  expect(page).to have_current_path(event_path(event), ignore_query: true)
  expect(page.status_code).to eq(200)
  expect(page).to have_text(title)
end
