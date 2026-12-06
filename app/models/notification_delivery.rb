class NotificationDelivery < ApplicationRecord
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
    new_status = PROVIDER_STATUSES[reported_status]
    return unless new_status

    with_lock do
      next unless channel == "sms" && provider_id == sid
      next if %w[ delivered failed skipped ].include?(status)
      next if status == new_status || (status == "sent" && new_status == "submitted")

      update!(status: new_status)
    end
  end
end
