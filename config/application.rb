require_relative "boot"

require "rails/all"

# Require the gems listed in Gemfile, including any gems
# you've limited to :test, :development, or :production.
Bundler.require(*Rails.groups)

module Lumaful
  class Application < Rails::Application
    # Initialize configuration defaults for originally generated Rails version.
    config.load_defaults 8.1

    # Where Premium payments go. The test environment swaps in a fake.
    config.x.billing_gateway = "Billing::StripeGateway"

    config.x.school_verification.approved_domains = {
      "nyu.edu" => "NYU",
      "brooklyn.cuny.edu" => "Brooklyn College"
    }
    config.x.school_verification.link_duration = 20.minutes
    config.x.school_verification.request_limit = 3
    config.x.school_verification.request_window = 1.hour

    config.x.twilio.account_sid = ENV["TWILIO_ACCOUNT_SID"]
    config.x.twilio.auth_token = ENV["TWILIO_AUTH_TOKEN"]
    config.x.twilio.from_number = ENV["TWILIO_FROM_NUMBER"]
    config.x.twilio.status_callback_url = ENV["TWILIO_STATUS_CALLBACK_URL"]

    # Please, add to the `ignore` list any other `lib` subdirectories that do
    # not contain `.rb` files, or that should not be reloaded or eager loaded.
    # Common ones are `templates`, `generators`, or `middleware`, for example.
    config.autoload_lib(ignore: %w[assets tasks])

    # Configuration for the application, engines, and railties goes here.
    #
    # These settings can be overridden in specific environments using the files
    # in config/environments, which are processed later.
    #
    # config.time_zone = "Central Time (US & Canada)"
    # config.eager_load_paths << Rails.root.join("extras")
  end
end
