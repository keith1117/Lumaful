class Plan < ApplicationRecord
  FREE = "Free".freeze

  has_many :users, dependent: :restrict_with_exception

  validates :name, presence: true, uniqueness: { case_sensitive: false }

  # Two sign-ups can try to create the plan at the same moment; the loser
  # uses the row the winner just inserted.
  def self.free
    find_or_create_by!(name: FREE)
  rescue ActiveRecord::RecordNotUnique, ActiveRecord::RecordInvalid
    find_by!(name: FREE)
  end
end
