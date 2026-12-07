class BuddyMatchingsController < ApplicationController
  before_action :authenticate_user!
  before_action :set_event

  # POST /events/:event_id/buddy_matching
  def create
    rsvp = current_user.event_rsvps.going.find_by(event: @event)

    if rsvp&.update(open_to_buddies: true)
      redirect_to @event, notice: "You're open to meeting other attendees."
    else
      redirect_to @event, alert: "RSVP as Going to find a buddy."
    end
  end

  # DELETE /events/:event_id/buddy_matching
  def destroy
    current_user.event_rsvps.find_by(event: @event)&.update(open_to_buddies: false)
    redirect_to @event, notice: "You left buddy matching."
  end

  private
    def set_event
      @event = Event.find(params.expect(:event_id))
      deny_event_access unless Event.visible_to(current_user).exists?(@event.id)
    end
end
