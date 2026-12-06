class EventRsvp < ApplicationRecord
  belongs_to :event
  belongs_to :user

  scope :going, -> { where(status: 0) }
end
