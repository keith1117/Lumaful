class CommunitiesController < ApplicationController
  COMMUNITY_FIELDS = %i[ id name school_id ].freeze

  before_action :authenticate_user!

  def index
    @communities = Community.eligible_for(current_user).order(:name)
    respond_to do |format|
      format.html
      format.json { render json: @communities, only: COMMUNITY_FIELDS }
    end
  end

  def show
    @community = Community.find(params.expect(:id))
    return deny_access("Verify your school email to view this community.") unless @community.eligible_for?(current_user)

    respond_to do |format|
      format.html
      format.json { render json: @community, only: COMMUNITY_FIELDS }
    end
  end

  def joined
    @memberships = current_user.community_memberships.where(status: "active").includes(:community).order(:id)
    respond_to do |format|
      format.html
      format.json { render json: @memberships.map(&:community), only: COMMUNITY_FIELDS }
    end
  end
end
