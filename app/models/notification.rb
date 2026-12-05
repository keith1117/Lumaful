class Notification < ApplicationRecord
  UNAVAILABLE = "Event details are unavailable."
  TYPES = %w[ registration_confirmation event_update event_cancellation reminder ].freeze

  belongs_to :user
  belongs_to :event, optional: true
  has_many :deliveries, class_name: "NotificationDelivery", dependent: :destroy

  validates :notification_type, inclusion: { in: TYPES }
  validates :body, presence: true

  def unread_in_app?
    read_at.nil? && deliveries.any? { |delivery| delivery.channel == "in_app" && delivery.status == "delivered" }
  end
end
