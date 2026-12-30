class BuddyRequest < ApplicationRecord
  belongs_to :event
  belongs_to :sender, class_name: "User"
  belongs_to :receiver, class_name: "User"

  enum :status, { pending: 0, accepted: 1, declined: 2 }
  # What the receiver can reply with.
  ANSWERS = %w[accepted declined].freeze

  # A request between two people for an event, no matter who sent it.
  scope :between, ->(user, other) { where(sender: user, receiver: other).or(where(sender: other, receiver: user)) }
  # Requests I sent or received.
  scope :involving, ->(user) { where(sender: user).or(where(receiver: user)) }

  # My request status with each person at an event, like { priya.id => "pending" },
  # so the buddies page knows when to hide the "Send buddy request" button.
  def self.statuses_for(user, event)
    where(event: event).involving(user).to_h do |request|
      [ request.other_person_id(user), request.status ]
    end
  end

  def other_person_id(user)
    sender_id == user.id ? receiver_id : sender_id
  end

  # Saves the receiver's reply. False if it was already answered or the
  # reply isn't accept or decline.
  def answer(reply)
    return false unless pending? && reply.in?(ANSWERS)

    update(status: reply)
  end

  validate :not_sent_to_yourself
  validate :no_request_between_us_yet, on: :create
  validate :both_in_buddy_matching, on: :create

  private
    def not_sent_to_yourself
      errors.add(:receiver, "can't be yourself") if sender_id.present? && sender_id == receiver_id
    end

    def no_request_between_us_yet
      return unless event && sender && receiver
      return unless BuddyRequest.where(event: event).between(sender, receiver).exists?

      errors.add(:receiver, "already has a buddy request with you for this event")
    end

    def both_in_buddy_matching
      return unless event && sender && receiver
      return if event.event_rsvps.looking_for_buddies.where(user: [ sender, receiver ]).count == 2

      errors.add(:base, "Both of you need to be in buddy matching for this event.")
    end
end
