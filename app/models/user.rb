class User < ApplicationRecord
  has_many :events, dependent: :destroy
  has_many :event_rsvps, dependent: :destroy
  has_many :event_posts, dependent: :destroy
end
