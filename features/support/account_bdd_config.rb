require "rspec/expectations"

World(RSpec::Matchers)

# These specifications use regular forms and the in-process RackTest browser.
# No separate Rails server, JavaScript driver, or external browser is required.
Before("@account_flow") do
  Capybara.current_driver = :rack_test
end
