class BuddyRequestsController < ApplicationController
  before_action :authenticate_user!
  before_action :set_event

  # POST /events/:event_id/buddy_requests
  def create
    receiver = User.find(params.expect(:receiver_id))
    buddy_request = @event.buddy_requests.new(sender: current_user, receiver: receiver)

    if buddy_request.save
      redirect_to event_buddies_path(@event), notice: "Buddy request sent to #{receiver.name}."
    else
      redirect_to event_buddies_path(@event), alert: "You can't send a buddy request to #{receiver.name}."
    end
  end

  private
    def set_event
      @event = Event.find(params.expect(:event_id))
      deny_event_access unless Event.visible_to(current_user).exists?(@event.id)
    end
end
