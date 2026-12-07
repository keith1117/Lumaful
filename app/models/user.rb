class User < ApplicationRecord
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

  def school_verified?
    verified_school_id.present? && school_verified_at.present?
  end
end
