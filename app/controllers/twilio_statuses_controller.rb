class TwilioStatusesController < ApplicationController
  skip_forgery_protection only: :create

  def create
    fields = request.request_parameters
    token = Rails.configuration.x.twilio.auth_token
    signature = request.headers["X-Twilio-Signature"]
    return head :forbidden if token.blank? || signature.blank? || !fields.values.all?(String)

    validator = Twilio::Security::RequestValidator.new(token)
    return head :forbidden unless validator.validate(request.original_url, fields, signature)

    sid = fields["MessageSid"]
    delivery_for_callback(sid)&.record_provider_status!(sid, fields["MessageStatus"]) if sid.present?
    head :no_content
  end

  private

  def delivery_for_callback(sid)
    delivery_token = request.query_parameters["delivery_token"]
    case delivery_token
    when nil
      NotificationDelivery.find_by(channel: "sms", provider_id: sid)
    when String
      NotificationDelivery.find_signed(delivery_token, purpose: NotificationDelivery::TWILIO_CALLBACK_PURPOSE)
    end
  end
end
