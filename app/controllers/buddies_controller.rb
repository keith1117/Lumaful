class BuddiesController < ApplicationController
  include VisibleEvent

  # GET /events/:event_id/buddies
  def index
    @joined = @event.event_rsvps.looking_for_buddies.exists?(user: current_user)
    @matches = BuddyMatcher.new(@event, current_user).matches
    @buddies = current_user.buddies_for(@event)
    @request_status = BuddyRequest.statuses_for(current_user, @event)
    @incoming_requests = @event.buddy_requests.pending.where(receiver: current_user).includes(:sender)
  end
end
