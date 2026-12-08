class EventRsvp < ApplicationRecord
  GOING = 0
  MAYBE = 1
  NOT_GOING = 2
  STATUSES = { "0" => GOING, "going" => GOING, "1" => MAYBE, "maybe" => MAYBE,
               "2" => NOT_GOING, "not_going" => NOT_GOING }.freeze
  LABELS = { GOING => "Going", MAYBE => "Maybe", NOT_GOING => "Can't Go" }.freeze

  belongs_to :event
  belongs_to :user

  validates :user_id, uniqueness: { scope: :event_id }

  scope :going, -> { where(status: GOING) }
  scope :maybe, -> { where(status: MAYBE) }
  scope :confirmed, -> { going.where(admission_state: "confirmed") }

  def self.response_status(value)
    STATUSES[value.to_s]
  end

  def label
    LABELS[status]
  end

  def confirmed_attendance?
    status == GOING && admission_state == "confirmed"
  end
end
