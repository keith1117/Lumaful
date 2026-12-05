class CommunityMembershipsController < ApplicationController
  before_action :authenticate_user!
  before_action :set_community

  def create
    unless current_user.school_verified? && current_user.verified_school_id == @community.school_id
      return render plain: "Verify your school email to join this community.", status: :forbidden
    end

    membership = current_user.community_memberships.find_or_create_by!(community: @community)
    membership.update!(status: "active") unless membership.status == "active"
    head :no_content
  end

  def destroy
    current_user.community_memberships.find_by(community: @community)&.destroy!
    head :no_content
  end

  private

  def set_community
    @community = Community.find(params.expect(:community_id))
  end
end
