class Notification < ApplicationRecord
  UNAVAILABLE = "Event details are unavailable."
  TYPES = %w[ registration_confirmation event_update event_cancellation reminder ].freeze

  belongs_to :user
  belongs_to :event, optional: true
  has_many :deliveries, class_name: "NotificationDelivery", dependent: :destroy

  validates :notification_type, inclusion: { in: TYPES }
  validates :body, presence: true

  before_validation :set_reminder_identity, on: :create, if: :reminder?

  def self.reminder_source_key(start_time)
    start_time.utc.iso8601(6)
  end

  def reminder?
    notification_type == "reminder"
  end

  def unread_in_app?
    read_at.nil? && deliveries.any? { |delivery| delivery.channel == "in_app" && delivery.status == "delivered" }
  end

  def eligible_for_delivery?
    return false unless event && Event.visible_to(user).exists?(event.id)
    return event.canceled? if notification_type == "event_cancellation"
    return false unless event.published?

    attendance = event.event_rsvps.confirmed.find_by(user: user)
    attendance.present? && (!reminder? || reminder_due_for?(attendance))
  end

  private

  def reminder_due_for?(attendance)
    return false unless scheduled_start&.future? && event.starts_at == scheduled_start

    due_at = event.reminder_due_at
    confirmed_at = attendance.confirmed_at || attendance.created_at
    confirmed_at <= due_at && due_at <= Time.current
  end

  def set_reminder_identity
    self.scheduled_start ||= event&.starts_at
    self.source_key ||= self.class.reminder_source_key(scheduled_start) if scheduled_start
  end
end
