class Event < ApplicationRecord
  PUBLIC_VISIBILITY = 0
  PRIVATE_VISIBILITY = 1
  SCHOOL_VISIBILITY = 2
  REMINDER_GRACE_PERIOD = 5.minutes
  CATEGORIES = %w[Tech Music Sports Art Business].freeze

  enum :status, { published: 0, canceled: 1 }, validate: true

  belongs_to :user
  belongs_to :community, optional: true
  has_many :event_rsvps, dependent: :destroy
  has_many :going_attendees, -> { merge(EventRsvp.going) }, through: :event_rsvps, source: :user
  has_many :event_posts, dependent: :destroy
  has_many :saved_events, dependent: :delete_all
  has_many :buddy_requests, dependent: :delete_all

  validates :category, inclusion: { in: CATEGORIES }, allow_blank: true

  # Events that haven't started yet.
  scope :upcoming, -> { where("events.starts_at > ?", Time.current) }
  # No category picked means no filter.
  scope :in_category, ->(category) { where(category: category) if category.present? }

  def self.visible_to(member)
    public_events = where(visibility: PUBLIC_VISIBILITY)
    return public_events unless member

    visible_events = public_events.or(where(visibility: PRIVATE_VISIBILITY, user: member))
    return visible_events unless member.school_verified?

    memberships = member.community_memberships.where(status: "active").joins(:community)
      .where(communities: { school_id: member.verified_school_id })
    visible_events.or(where(visibility: SCHOOL_VISIBILITY, community_id: memberships.select(:community_id)))
  end

  # Everything the events page filters by, soonest event first.
  def self.discover(query: nil, category: nil, location: nil)
    upcoming.search(query).in_category(category).near(location).order(:starts_at)
  end

  # Looks for the keyword in the title or description. Case and extra spaces
  # don't matter, and an empty search returns every event.
  def self.search(query)
    pattern = contains_pattern(query)
    return all unless pattern

    where("events.title ILIKE :pattern OR events.description ILIKE :pattern", pattern: pattern)
  end

  # Matches part of the location, so "brook" finds Brooklyn.
  def self.near(location)
    pattern = contains_pattern(location)
    return all unless pattern

    where("events.location ILIKE ?", pattern)
  end

  # Turns what the user typed into a safe "contains" pattern for ILIKE, or nil
  # if they left it blank.
  def self.contains_pattern(text)
    term = text.to_s.squish
    "%#{sanitize_sql_like(term)}%" if term.present?
  end
  private_class_method :contains_pattern

  def public_event?
    visibility == PUBLIC_VISIBILITY
  end

  def accepts_rsvps?
    published? && starts_at&.future?
  end

  def reminder_due_at
    starts_at - 24.hours if starts_at
  end

  def reminder_window_open?
    due_at = reminder_due_at
    now = Time.current
    due_at && due_at <= now && now < due_at + REMINDER_GRACE_PERIOD
  end
end
