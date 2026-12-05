class CommunityMembershipsController < ApplicationController
  before_action :authenticate_user!

  def create
    community = Community.find(params.expect(:community_id))
    unless community.school_id.present? && current_user.verified_school_id == community.school_id &&
        current_user.school_verified_at.present?
      return render plain: "Verify your school email to join this community.", status: :forbidden
    end

    membership = current_user.community_memberships.find_or_create_by!(community: community)
    membership.update!(status: "active") unless membership.status == "active"
    head :no_content
  end

  def destroy
    community = Community.find(params.expect(:community_id))
    current_user.community_memberships.find_by(community: community)&.destroy!
    head :no_content
  end
end
