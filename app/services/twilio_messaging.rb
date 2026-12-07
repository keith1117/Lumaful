require "uri"

class TwilioMessaging
  def self.client
    options = Rails.configuration.x.twilio
    return options.client if options.client
    return if [ options.account_sid, options.auth_token, options.from_number ].any?(&:blank?)

    Twilio::REST::Client.new(options.account_sid, options.auth_token)
  end

  def self.submit(client, to:, delivery:)
    options = Rails.configuration.x.twilio
    fields = { from: options.from_number, to: to, body: delivery.notification.body }
    if options.status_callback_url.present?
      callback = URI(options.status_callback_url)
      query = URI.decode_www_form(callback.query.to_s)
      query.reject! { |key, _| key == "delivery_token" }
      query << [ "delivery_token", delivery.signed_id(purpose: NotificationDelivery::TWILIO_CALLBACK_PURPOSE) ]
      callback.query = URI.encode_www_form(query)
      fields[:status_callback] = callback.to_s
    end
    client.messages.create(**fields)
  end
end
