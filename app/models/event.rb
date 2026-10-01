class Event < ApplicationRecord
  belongs_to :user
  has_many :event_rsvps, dependent: :destroy
  has_many :event_posts, dependent: :destroy
end
