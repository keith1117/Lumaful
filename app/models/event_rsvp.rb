class EventRsvp < ApplicationRecord
  GOING = 0

  belongs_to :event
  belongs_to :user

  scope :going, -> { where(status: GOING) }
  scope :confirmed, -> { going.where(admission_state: "confirmed") }

  def confirmed_attendance?
    status == GOING && admission_state == "confirmed"
  end
end
