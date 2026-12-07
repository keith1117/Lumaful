require "faraday"

class NotificationDeliveryJob < ApplicationJob
  SMS_RETRY_DELAYS = [ 30.seconds, 1.minute ].freeze

  def perform(delivery_id)
    delivery = NotificationDelivery.find_by(id: delivery_id)
    return unless delivery

    preferences = claim_attempt(delivery)
    return unless preferences

    send_through_channel(delivery, preferences)
  end

  private

  def claim_attempt(delivery)
    delivery.with_lock do
      next unless delivery.ready_for_attempt? || delivery.uncertain_sms?

      preferences = eligible_preferences(delivery)
      unless preferences
        delivery.update!(status: "skipped") if delivery.status == "queued"
        next
      end

      if delivery.uncertain_sms?
        check_sms_result(delivery)
        next
      end

      delivery.update!(status: "unknown", provider_id: nil, retryable: false, retry_at: nil)
      preferences
    end
  end

  def eligible_preferences(delivery)
    notification = delivery.notification
    preferences = NotificationPreference.for(notification.user)
    if notification.eligible_for_delivery? && preferences.channel_available?(delivery.channel, reminder: notification.reminder?)
      preferences
    end
  end

  def send_through_channel(delivery, preferences)
    case delivery.channel
    when "in_app"
      delivery.update!(status: "delivered")
    when "email"
      EventNotificationMailer.event_notice(delivery.notification, preferences.delivery_email).deliver_now
      delivery.update!(status: "sent")
    when "sms"
      send_sms(delivery, preferences.delivery_phone)
    end
  rescue Twilio::REST::RestError => error
    case error.status_code.to_i
    when 429
      schedule_sms_retry(delivery)
    when 400..499
      delivery.update!(status: "failed")
    end
  rescue Net::SMTPError
    delivery.update!(status: "failed")
  rescue Faraday::Error, IOError, SocketError, Timeout::Error
    # An interrupted send may have reached the provider.
    nil
  end

  def schedule_sms_retry(delivery)
    delay = SMS_RETRY_DELAYS[delivery.sms_retry_count]
    return delivery.update!(status: "failed") unless delay

    retry_at = delay.from_now
    delivery.update!(status: "failed", retryable: true, retry_at: retry_at,
      sms_retry_count: delivery.sms_retry_count + 1)
    self.class.set(wait_until: retry_at).perform_later(delivery.id)
  end

  def send_sms(delivery, number)
    client = TwilioMessaging.client
    return delivery.update!(status: "failed", retryable: true) unless client

    message = TwilioMessaging.submit(client, to: number, body: delivery.notification.body)
    status = NotificationDelivery::PROVIDER_STATUSES.fetch(message.status, "unknown")
    delivery.update!(provider_id: message.sid, status: status)
  end

  def check_sms_result(delivery)
    client = TwilioMessaging.client
    return unless client

    sid = delivery.provider_id
    result = client.messages(sid).fetch
    delivery.record_provider_status!(sid, result.status)
  rescue Twilio::REST::RestError, Faraday::Error, IOError, SocketError, Timeout::Error
    nil
  end
end
