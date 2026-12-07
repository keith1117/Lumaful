class CommunityMembershipsController < ApplicationController
  before_action :authenticate_user!
  before_action :set_community

  def create
    unless @community.eligible_for?(current_user)
      return deny_access("Verify your school email to join this community.")
    end

    membership = current_user.community_memberships.find_or_create_by!(community: @community)
    membership.update!(status: "active") unless membership.status == "active"
    membership_response("Joined #{@community.name}.")
  end

  def destroy
    membership = current_user.community_memberships.find_by(community: @community)
    return membership_response("No membership to remove.") unless membership

    membership.destroy!
    membership_response("Left #{@community.name}.")
  end

  private

  def set_community
    @community = Community.find(params.expect(:community_id))
  end

  def membership_response(message)
    if params[:format] == "html"
      redirect_to my_communities_path, notice: message, status: :see_other
    else
      head :no_content
    end
  end
end
