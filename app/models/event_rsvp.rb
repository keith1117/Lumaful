class EventRsvp < ApplicationRecord
  GOING = 0
  STATUSES = { "0" => GOING, "going" => GOING, "1" => 1, "maybe" => 1, "2" => 2, "not_going" => 2 }.freeze

  belongs_to :event
  belongs_to :user

  scope :going, -> { where(status: GOING) }
  scope :confirmed, -> { going.where(admission_state: "confirmed") }
  # Going attendees who joined buddy matching.
  scope :looking_for_buddies, -> { going.where(open_to_buddies: true) }

  # Only checked when someone joins, so changing an RSVP later still saves.
  # They just stop showing up in matches because they're no longer Going.
  validate :only_going_attendees_join_matching, if: :will_save_change_to_open_to_buddies?

  def self.response_status(value)
    STATUSES[value.to_s]
  end

  def confirmed_attendance?
    status == GOING && admission_state == "confirmed"
  end

  private
    def only_going_attendees_join_matching
      return unless open_to_buddies? && status != GOING

      errors.add(:open_to_buddies, "is only for attendees who are Going")
    end
end
