class EventPost < ApplicationRecord
  belongs_to :event
  belongs_to :user

  validates :body, presence: true

  def editable_by?(member)
    activity_kind == "comment" && user_id == member&.id
  end
end
