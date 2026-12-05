class Event < ApplicationRecord
  belongs_to :user
  has_many :event_rsvps, dependent: :destroy
  has_many :event_posts, dependent: :destroy

  # Result of the last geocoding attempt (:found, :not_found or :error), so the
  # controller can warn the host. Not stored in the database.
  attr_reader :geocode_result, :geocoded_place

  scope :in_person, -> { where(online: false) }
  scope :with_coordinates, -> { where.not(latitude: nil).where.not(longitude: nil) }
  scope :upcoming, -> { where(starts_at: Time.current..) }
  # Events that get a pin on the events map.
  scope :mappable, -> { in_person.with_coordinates.upcoming }

  before_save :geocode_location, if: -> { will_save_change_to_location? || will_save_change_to_online? }

  def mappable?
    !online? && latitude.present? && longitude.present?
  end

  private

  def geocode_location
    if online?
      self.latitude = self.longitude = nil
      return
    end

    result = MapboxGeocoder.geocode(location)
    @geocode_result = result.status
    @geocoded_place = result.place_name
    self.latitude = result.latitude
    self.longitude = result.longitude
  end
end
