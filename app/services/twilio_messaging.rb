class TwilioMessaging
  def self.client
    options = Rails.configuration.x.twilio
    return options.client if options.client
    return if [ options.account_sid, options.auth_token, options.from_number ].any?(&:blank?)

    Twilio::REST::Client.new(options.account_sid, options.auth_token)
  end

  def self.submit(client, to:, body:)
    options = Rails.configuration.x.twilio
    fields = { from: options.from_number, to: to, body: body }
    fields[:status_callback] = options.status_callback_url if options.status_callback_url.present?
    client.messages.create(**fields)
  end
end
