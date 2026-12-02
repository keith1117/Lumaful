# Shared SimpleCov settings for RSpec and Cucumber. Each suite reports under its
# own name and SimpleCov merges both runs into coverage/index.html.
SimpleCov.configure do
  load_profile "rails"
  enable_coverage :branch
end
