class Interest < ApplicationRecord
  PRESETS = %w[Tech Music Sports Art Business].freeze

  has_many :user_interests, dependent: :destroy
  has_many :users, through: :user_interests

  normalizes :name, with: ->(name) { name.squish }

  validates :name, presence: true, length: { maximum: 30 }, uniqueness: { case_sensitive: false }

  # Finds the interest no matter how it was typed, so "  tech " finds "Tech".
  # Builds a new one if nobody has picked it yet.
  def self.for(name)
    clean_name = name.to_s.squish
    find_by("LOWER(name) = ?", clean_name.downcase) || new(name: clean_name)
  end
end
