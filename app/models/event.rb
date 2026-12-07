class Event < ApplicationRecord
  PUBLIC_VISIBILITY = 0
  PRIVATE_VISIBILITY = 1
  SCHOOL_VISIBILITY = 2
  REMINDER_GRACE_PERIOD = 5.minutes

  enum :status, { published: 0, canceled: 1 }, validate: true

  belongs_to :user
  belongs_to :community, optional: true
  has_many :event_rsvps, dependent: :destroy
  has_many :going_attendees, -> { merge(EventRsvp.going) }, through: :event_rsvps, source: :user
  has_many :event_posts, dependent: :destroy
  has_many :saved_events, dependent: :delete_all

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
    public_events = where(visibility: PUBLIC_VISIBILITY)
    return public_events unless member

    visible_events = public_events.or(where(visibility: PRIVATE_VISIBILITY, user: member))
    return visible_events unless member.school_verified?

    memberships = member.community_memberships.where(status: "active").joins(:community)
      .where(communities: { school_id: member.verified_school_id })
    visible_events.or(where(visibility: SCHOOL_VISIBILITY, community_id: memberships.select(:community_id)))
  end

  def public_event?
    visibility == PUBLIC_VISIBILITY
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

  def reminder_due_at
    starts_at - 24.hours if starts_at
  end

  def reminder_window_open?
    due_at = reminder_due_at
    now = Time.current
    due_at && due_at <= now && now < due_at + REMINDER_GRACE_PERIOD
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
end
