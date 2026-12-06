Devise.setup do |config|
  require "devise/orm/active_record"

  config.stretches = Rails.env.test? ? 1 : 12
  config.responder.error_status = :unprocessable_content
  config.responder.redirect_status = :see_other
end
