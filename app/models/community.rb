class Community < ApplicationRecord
  belongs_to :school, optional: true
  has_many :community_memberships, dependent: :delete_all
end
