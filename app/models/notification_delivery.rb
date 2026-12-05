class NotificationDelivery < ApplicationRecord
  belongs_to :notification

  validates :channel, inclusion: { in: NotificationPreference::CHANNEL_LABELS.keys }
  validates :status, inclusion: { in: %w[ queued sending submitted sent delivered failed unknown skipped ] }
end
