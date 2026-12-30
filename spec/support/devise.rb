# Lets request specs call sign_in(user) instead of posting to the sign-in form.
RSpec.configure do |config|
  config.include Devise::Test::IntegrationHelpers, type: :request
end
