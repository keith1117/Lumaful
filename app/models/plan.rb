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

  def self.free
    named(FREE)
  end

  def self.premium
    named(PREMIUM)
  end

  # Two requests can try to create a plan at the same moment; the loser
  # uses the row the winner just inserted.
  def self.named(name)
    find_or_create_by!(name: name)
  rescue ActiveRecord::RecordNotUnique, ActiveRecord::RecordInvalid
    find_by!(name: name)
  end
  private_class_method :named
end
