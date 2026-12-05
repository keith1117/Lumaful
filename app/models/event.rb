class Event < ApplicationRecord
  belongs_to :user
  has_many :event_rsvps, dependent: :destroy
  has_many :event_posts, dependent: :destroy

  # The MapboxGeocoder::Result from the last save that geocoded the location,
  # so the controller can tell the host what happened. Not stored.
  attr_reader :geocoding

  scope :in_person, -> { where(online: false) }
  scope :with_coordinates, -> { where.not(latitude: nil).where.not(longitude: nil) }
  scope :upcoming, -> { where(starts_at: Time.current..) }
  # Events that get a pin on the events map.
  scope :mappable, -> { in_person.with_coordinates.upcoming }

  before_save :geocode_location, if: -> { will_save_change_to_location? || will_save_change_to_online? }

  # :found, :not_found or :error, or nil when the last save didn't geocode.
  def geocode_result
    geocoding&.status
  end

  def mappable?
    !online? && latitude.present? && longitude.present?
  end

  private

  def geocode_location
    if online?
      self.latitude = self.longitude = nil
      return
    end

    @geocoding = MapboxGeocoder.geocode(location)
    self.latitude = geocoding.latitude
    self.longitude = geocoding.longitude
  end
end
