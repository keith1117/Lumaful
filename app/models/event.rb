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
  has_many :buddy_requests, dependent: :delete_all
  has_one_attached :graphic

  validates :title, presence: true
  validate :starts_in_the_future, on: :create
  validate :graphic_is_a_small_image, if: -> { graphic.attached? }

  validates :category, inclusion: { in: CATEGORIES }, allow_blank: true

  # No category picked means no filter.
  scope :in_category, ->(category) { where(category: category) if category.present? }
  # Events people can still go to: not canceled and not over yet.
  scope :still_happening, -> { published.not_ended }

  # The NominatimGeocoder::Result from the last save that geocoded the location,
  # so the controller can tell the host what happened. Not stored.
  attr_reader :geocoding

  scope :in_person, -> { where(online: false) }
  scope :with_coordinates, -> { where.not(latitude: nil).where.not(longitude: nil) }
  # Events still worth going to: not yet ended, or not yet started when there's no end time.
  scope :not_ended, -> { where("COALESCE(events.ends_at, events.starts_at) > ?", Time.current) }
  # Events that get a pin on the events map.
  scope :mappable, -> { published.in_person.with_coordinates.not_ended }

  before_save :geocode_location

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
    still_happening.search(query).in_category(category).near(location).order(:starts_at)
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

  # Guests keep seeing the buttons on a canceled event, disabled, so they can
  # tell why their RSVP can't change. Once an event starts they go away.
  def shows_rsvp_buttons_to?(member)
    !hosted_by?(member) && (accepts_rsvps? || canceled?)
  end

  def rsvp_for(member)
    event_rsvps.find_by(user: member) if member
  end

  def rsvp_counts
    { going: event_rsvps.going.count, maybe: event_rsvps.maybe.count }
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

  # :found, :not_found or :error, or nil when the last save didn't geocode.
  def geocode_result
    geocoding&.status
  end

  def mappable?
    !online? && latitude.present? && longitude.present?
  end

  def accepts_rsvps?
    published? && starts_at&.future?
  end

  def accepts_rsvp_from?(member)
    member.present? && user_id != member.id && accepts_rsvps?
  end

  def reminder_due_at
    starts_at - 24.hours if starts_at
  end

  def reminder_window_open?
    due_at = reminder_due_at
    now = Time.current
    due_at && due_at <= now && now < due_at + REMINDER_GRACE_PERIOD
  end

  def activity_entries
    event_posts.includes(:user).order(created_at: :desc, id: :desc)
  end

  def commentable_by?(member)
    member.present? && (user_id == member.id || event_rsvps.going.exists?(user: member))
  end

  private

  # Geocodes only when where the event happens has changed. Online events and
  # cleared addresses lose their pin without geocoding.
  def geocode_location
    @geocoding = nil
    return unless will_save_change_to_location? || will_save_change_to_online?

    @geocoding = NominatimGeocoder.geocode(location) if needs_a_venue_pin?
    self.latitude = geocoding&.latitude
    self.longitude = geocoding&.longitude
  end

  def needs_a_venue_pin?
    !online? && location.present?
  end

  def starts_in_the_future
    errors.add(:base, :starts_in_the_past) if starts_at && starts_at <= Time.current
  end

  def graphic_is_a_small_image
    errors.add(:graphic, :not_an_image) unless graphic.blob.content_type.in?(GRAPHIC_CONTENT_TYPES)
    errors.add(:graphic, :too_large) if graphic.blob.byte_size > GRAPHIC_MAX_SIZE
  end
end
