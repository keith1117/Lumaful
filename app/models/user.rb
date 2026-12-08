class User < ApplicationRecord
  MAX_INTERESTS = 10

  devise :database_authenticatable, :registerable

  enum :role, { user: 0, moderator: 1, admin: 2 }, validate: true

  belongs_to :verified_school, class_name: "School", optional: true
  belongs_to :plan, optional: true

  has_many :community_memberships, dependent: :delete_all
  has_many :events, dependent: :destroy
  has_many :event_rsvps, dependent: :destroy
  has_many :event_posts, dependent: :destroy
  has_many :saved_events, dependent: :delete_all
  has_many :school_verification_requests, dependent: :delete_all
  has_one :notification_preference, dependent: :destroy
  has_one :subscription, dependent: :destroy
  has_one :checkout_session, dependent: :delete
  has_many :notifications, dependent: :destroy
  has_many :user_interests, dependent: :destroy
  has_many :interests, through: :user_interests
  has_many :sent_buddy_requests, class_name: "BuddyRequest", foreign_key: :sender_id,
    inverse_of: :sender, dependent: :delete_all
  has_many :received_buddy_requests, class_name: "BuddyRequest", foreign_key: :receiver_id,
    inverse_of: :receiver, dependent: :delete_all

  normalizes :email, with: ->(email) { email.strip.downcase }

  # Checked when the value is set, so older rows with bad data can still save
  # other changes. Uniqueness is always checked.
  validates :name, presence: true, if: -> { new_record? || will_save_change_to_name? }
  validates :email, presence: true, format: { with: URI::MailTo::EMAIL_REGEXP },
    if: -> { new_record? || will_save_change_to_email? }
  validates :email, uniqueness: { case_sensitive: false }
  validates :password, presence: true, length: { minimum: 8 }, confirmation: true, if: :password_required?
  validates :password_confirmation, presence: true, unless: -> { password_confirmation.nil? }

  before_create { self.plan ||= Plan.free }

  def premium?
    subscription.present? && subscription.current?
  end

  def current_plan
    premium? ? Plan.premium : Plan.free
  end

  def active_hosted_events_count
    events.still_happening.count
  end

  def over_event_limit?
    active_hosted_events_count > current_plan.max_active_events
  end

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

  # People I'm going to an event with: accepted requests I sent or received.
  def buddies_for(event)
    accepted = BuddyRequest.accepted.where(event: event)
    User.where(id: accepted.where(sender: self).select(:receiver_id))
      .or(User.where(id: accepted.where(receiver: self).select(:sender_id)))
  end

  # Events I can see and still go to, in the categories I'm interested in.
  # Case doesn't matter, so an older "tech" interest still matches Tech events.
  def recommended_events
    Event.visible_to(self).still_happening
      .where("LOWER(events.category) IN (?)", interests.select("LOWER(interests.name)"))
      .order(:starts_at)
  end

  private

  # Only check passwords when one is being set. Accounts created without a
  # password (seeds, other features' fixtures) stay valid; sign-up always sends one.
  def password_required?
    !password.nil? || !password_confirmation.nil?
  end
end
