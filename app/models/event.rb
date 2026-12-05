class Event < ApplicationRecord
  PUBLIC_VISIBILITY = 0

  belongs_to :user
  has_many :event_rsvps, dependent: :destroy
  has_many :event_posts, dependent: :destroy
  has_many :saved_events, dependent: :delete_all

  def public_event?
    visibility == PUBLIC_VISIBILITY
  end
end
