class NotificationDelivery < ApplicationRecord
  TWILIO_CALLBACK_PURPOSE = :twilio_status

  PROVIDER_STATUSES = {
    "accepted" => "submitted", "scheduled" => "submitted", "queued" => "submitted", "sending" => "submitted",
    "sent" => "sent", "delivered" => "delivered", "failed" => "failed", "undelivered" => "failed",
    "canceled" => "failed"
  }.freeze

  belongs_to :notification

  validates :channel, inclusion: { in: NotificationPreference::CHANNEL_LABELS.keys }
  validates :status, inclusion: { in: %w[ queued sending submitted sent delivered failed unknown skipped ] }

  def ready_for_attempt?
    return true if status == "queued"
    return false unless status == "failed" && retryable?

    retry_at.nil? || retry_at <= Time.current
  end

  def uncertain_sms?
    channel == "sms" && status == "unknown" && provider_id.present?
  end

  def record_provider_status!(sid, reported_status)
    return if sid.blank?

    with_lock do
      awaiting_sid = status == "unknown" && provider_id.nil?
      next unless channel == "sms" && (provider_id == sid || awaiting_sid)
      next if %w[ delivered failed skipped ].include?(status)

      new_status = PROVIDER_STATUSES.fetch(reported_status, status)
      next if status == "sent" && new_status == "submitted"

      update!(provider_id: sid, status: new_status) if awaiting_sid || status != new_status
    end
  end
end
