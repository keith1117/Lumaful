class User < ApplicationRecord
  MAX_INTERESTS = 10

  devise :database_authenticatable

  belongs_to :verified_school, class_name: "School", optional: true

  has_many :community_memberships, dependent: :delete_all
  has_many :events, dependent: :destroy
  has_many :event_rsvps, dependent: :destroy
  has_many :event_posts, dependent: :destroy
  has_many :saved_events, dependent: :delete_all
  has_many :school_verification_requests, dependent: :delete_all
  has_one :notification_preference, dependent: :destroy
  has_many :notifications, dependent: :destroy
  has_many :user_interests, dependent: :destroy
  has_many :interests, through: :user_interests

  def school_verified?
    verified_school_id.present? && school_verified_at.present?
  end

  # Saves what was picked on the interests page and replaces the old list.
  # Blanks and repeats are dropped. If anything is invalid, nothing changes.
  def replace_interests!(names)
    chosen = names.to_a.compact_blank
      .map { |name| Interest.for(name) }
      .uniq { |interest| interest.name.downcase }

    if chosen.size > MAX_INTERESTS
      errors.add(:base, "You can pick up to #{MAX_INTERESTS} interests.")
      raise ActiveRecord::RecordInvalid, self
    end

    transaction do
      chosen.each { |interest| interest.save! if interest.new_record? }
      self.interests = chosen
    end
  end

  # Upcoming events I'm allowed to see in the categories I'm interested in.
  # Case doesn't matter, so an older "tech" interest still matches Tech events.
  def recommended_events
    Event.visible_to(self).published.not_ended
      .where("LOWER(events.category) IN (?)", interests.select("LOWER(interests.name)"))
      .order(:starts_at)
  end
end
