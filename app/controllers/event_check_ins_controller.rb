class EventCheckInsController < ApplicationController
  before_action :authenticate_user!
  before_action :set_event
  before_action :require_host

  def index
    attendees = @event.event_rsvps.going
    @checked_in_count = attendees.checked_in.count
    @query = params[:q].to_s
    @rsvps = attendees.joins(:user).includes(:user).matching(@query).order("users.name", "users.email")
  end

  def create
    rsvp = @event.event_rsvps.find_by(id: params[:event_rsvp_id])
    return render plain: "Attendee not found for this event", status: :not_found unless rsvp

    if rsvp.check_in
      redirect_to event_check_ins_path(@event), notice: "#{rsvp.user.name} checked in."
    elsif rsvp.eligible_for_check_in?
      redirect_to event_check_ins_path(@event), alert: "Unable to check in attendee"
    else
      redirect_to event_check_ins_path(@event), alert: "Attendee is not eligible for check-in"
    end
  end

  private

  def set_event
    @event = Event.find(params.expect(:event_id))
  end

  def require_host
    deny_access("Access denied") unless @event.user_id == current_user.id
  end
end
