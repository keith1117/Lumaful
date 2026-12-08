class Event < ApplicationRecord
  PUBLIC_VISIBILITY = 0
  PRIVATE_VISIBILITY = 1
  SCHOOL_VISIBILITY = 2
  GRAPHIC_CONTENT_TYPES = %w[ image/jpeg image/png ].freeze
  GRAPHIC_MAX_SIZE = 5.megabytes
  REMINDER_GRACE_PERIOD = 5.minutes
  CATEGORIES = %w[Tech Music Sports Art Business].freeze

  enum :status, { published: 0, canceled: 1 }, validate: true
  enum :visibility, { public: PUBLIC_VISIBILITY, private: PRIVATE_VISIBILITY, school_only: SCHOOL_VISIBILITY }, prefix: true

  belongs_to :user
  belongs_to :community, optional: true
  has_many :event_rsvps, dependent: :destroy
  has_many :going_attendees, -> { merge(EventRsvp.going) }, through: :event_rsvps, source: :user
  has_many :event_posts, dependent: :destroy
  has_many :saved_events, dependent: :delete_all
  has_one_attached :graphic

  validates :title, presence: true
  validate :starts_in_the_future, on: :create
  validate :graphic_is_a_small_image, if: -> { graphic.attached? }

  validates :category, inclusion: { in: CATEGORIES }, allow_blank: true

  # Events that haven't started yet.
  scope :upcoming, -> { where("events.starts_at > ?", Time.current) }
  # No category picked means no filter.
  scope :in_category, ->(category) { where(category: category) if category.present? }

  def self.visible_to(member)
    public_events = visibility_public
    return public_events unless member

    visible_events = public_events.or(visibility_private.where(user: member))
    return visible_events unless member.school_verified?

    memberships = member.community_memberships.where(status: "active").joins(:community)
      .where(communities: { school_id: member.verified_school_id })
    visible_events.or(visibility_school_only.where(community_id: memberships.select(:community_id)))
  end

  # Everything the events page filters by, soonest event first. Canceled
  # events are left out since nobody can go to them.
  def self.discover(query: nil, category: nil, location: nil)
    published.upcoming.search(query).in_category(category).near(location).order(:starts_at)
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

  def hosted_by?(member)
    member.present? && user_id == member.id
  end

  def ended?
    finish = ends_at || starts_at
    finish.present? && finish <= Time.current
  end

  def editable_by?(member)
    hosted_by?(member) && !canceled? && !ended?
  end

  def cancelable_by?(member)
    hosted_by?(member) && !canceled?
  end

  def cancel
    assign_attributes(status: :canceled, canceled_at: Time.current)
  end

  def cancel!
    cancel
    save!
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

  private

  def starts_in_the_future
    errors.add(:base, :starts_in_the_past) if starts_at && starts_at <= Time.current
  end

  def graphic_is_a_small_image
    errors.add(:graphic, :not_an_image) unless graphic.blob.content_type.in?(GRAPHIC_CONTENT_TYPES)
    errors.add(:graphic, :too_large) if graphic.blob.byte_size > GRAPHIC_MAX_SIZE
  end
end
