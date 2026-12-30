class Community < ApplicationRecord
  belongs_to :school, optional: true
  has_many :community_memberships, dependent: :delete_all

  def self.eligible_for(member)
    return none unless member.school_verified?

    where(school_id: member.verified_school_id)
  end

  def eligible_for?(member)
    member.school_verified? && member.verified_school_id == school_id
  end
end
