class Event < ApplicationRecord
  belongs_to :user
  has_many :event_rsvps, dependent: :destroy
  has_many :event_posts, dependent: :destroy

  def activity_entries
    event_posts.order(created_at: :desc, id: :desc)
  end
end
