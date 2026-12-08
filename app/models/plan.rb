class Plan < ApplicationRecord
  PREMIUM_MONTHLY_PRICE = 5
  FREE = "Free".freeze
  PREMIUM = "Premium".freeze
  LIMITS = {
    FREE => { max_active_events: 2, featured_events: false },
    PREMIUM => { max_active_events: 5, featured_events: true }
  }.freeze

  has_many :users, dependent: :restrict_with_exception

  validates :name, presence: true, uniqueness: { case_sensitive: false }

  before_create { assign_attributes(LIMITS.fetch(name, {})) }

  # Two sign-ups can try to create the plan at the same moment; the loser
  # uses the row the winner just inserted.
  def self.free
    find_or_create_by!(name: FREE)
  rescue ActiveRecord::RecordNotUnique, ActiveRecord::RecordInvalid
    find_by!(name: FREE)
  end

  def self.premium
    find_or_create_by!(name: PREMIUM)
  end
end
