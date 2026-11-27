# Generic browser steps that any feature can use. Feature-specific steps live
# in their own files next to this one.

When("I fill in {string} with {string}") do |field, value|
  fill_in field, with: value
end

When("I select {string} from {string}") do |option, field|
  select option, from: field
end

When("I press {string}") do |button|
  click_button button
end

When("I follow {string}") do |link|
  click_link link
end

When("I check {string}") do |checkbox|
  check checkbox
end

When("I attach the file {string} to {string}") do |file_name, field|
  attach_file field, generated_upload_path(file_name)
end

Then("I should see {string}") do |text|
  expect(page).to have_content(text)
end

Then("I should not see {string}") do |text|
  expect(page).to have_no_content(text)
end

Then("I should see a(n) {string} button") do |label|
  expect(page).to have_button(label)
end

Then("I should not see a(n) {string} button") do |label|
  expect(page).to have_no_button(label)
end

Then("I should see a(n) {string} link") do |label|
  expect(page).to have_link(label)
end

Then("I should not see a(n) {string} link") do |label|
  expect(page).to have_no_link(label)
end
