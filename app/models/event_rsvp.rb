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
  scope :checked_in, -> { where.not(checked_in_at: nil) }
  # Going attendees who joined buddy matching.
  scope :looking_for_buddies, -> { going.where(open_to_buddies: true) }

  # Only checked when someone joins, so changing an RSVP later still saves.
  # They just stop showing up in matches because they're no longer Going.
  validate :only_going_attendees_join_matching, if: :will_save_change_to_open_to_buddies?

  def self.response_status(value)
    STATUSES[value.to_s]
  end

  def self.matching(query)
    term = query.to_s.squish
    return all if term.empty?

    joins(:user).where("users.name ILIKE :pattern OR users.email ILIKE :pattern",
      pattern: "%#{sanitize_sql_like(term)}%")
  end

  def label
    LABELS[status]
  end

  def confirmed_attendance?
    status == GOING && admission_state == "confirmed"
  end

  def checked_in?
    checked_in_at.present?
  end

  # Going RSVPs that aren't still pending approval or on the waitlist.
  def eligible_for_check_in?
    status == GOING && !admission_state.in?(%w[ pending waitlisted ])
  end

  # Locks the event, like RSVP changes do, so a check-in and an RSVP update
  # for the same event wait for each other. Eligibility is checked on the
  # reloaded row, not on what the page showed.
  def check_in
    event.with_lock do
      reload
      unless eligible_for_check_in?
        errors.add(:base, "Attendee is not eligible for check-in")
        next false
      end

      checked_in? || update(checked_in_at: Time.current)
    end
  end

  private
    def only_going_attendees_join_matching
      return unless open_to_buddies? && status != GOING

      errors.add(:open_to_buddies, "is only for attendees who are Going")
    end
end
