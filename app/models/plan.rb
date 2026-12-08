class Plan < ApplicationRecord
  FREE = "Free".freeze

  has_many :users, dependent: :restrict_with_exception

  validates :name, presence: true, uniqueness: { case_sensitive: false }

  def self.free
    find_or_create_by!(name: FREE)
  end
end
