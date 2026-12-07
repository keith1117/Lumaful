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
    if sid.present?
      NotificationDelivery.find_by(channel: "sms", provider_id: sid)&.record_provider_status!(sid, fields["MessageStatus"])
    end
    head :no_content
  end
end
