class EventRsvp < ApplicationRecord
  GOING = 0
  STATUSES = { "0" => GOING, "going" => GOING, "1" => 1, "maybe" => 1, "2" => 2, "not_going" => 2 }.freeze

  belongs_to :event
  belongs_to :user

  scope :going, -> { where(status: GOING) }
  scope :confirmed, -> { going.where(admission_state: "confirmed") }

  def self.response_status(value)
    STATUSES[value.to_s]
  end

  def confirmed_attendance?
    status == GOING && admission_state == "confirmed"
  end
end
