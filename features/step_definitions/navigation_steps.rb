# Shared navigation steps usable from any feature. Page names are resolved
# by `path_to` in features/support/paths.rb.

Given("I am on {string}") do |page_name|
  visit path_to(page_name)
end

When("I go to {string}") do |page_name|
  visit path_to(page_name)
end

Then("I should be on {string}") do |page_name|
  expect(page).to have_current_path(path_to(page_name))
end
