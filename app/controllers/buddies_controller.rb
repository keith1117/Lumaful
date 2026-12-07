class BuddiesController < ApplicationController
  before_action :authenticate_user!
  before_action :set_event

  # GET /events/:event_id/buddies
  def index
    @joined = @event.event_rsvps.looking_for_buddies.exists?(user: current_user)
    @matches = BuddyMatcher.new(@event, current_user).matches
    @buddies = current_user.buddies_for(@event)

    # The status of my request with each person, whoever sent it, so the page
    # knows when to hide the "Send buddy request" button.
    my_requests = @event.buddy_requests.where(sender: current_user)
      .or(@event.buddy_requests.where(receiver: current_user))
    @request_status = my_requests.to_h do |request|
      other_id = request.sender_id == current_user.id ? request.receiver_id : request.sender_id
      [ other_id, request.status ]
    end
  end

  private
    def set_event
      @event = Event.find(params.expect(:event_id))
      deny_event_access unless Event.visible_to(current_user).exists?(@event.id)
    end
end
