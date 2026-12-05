class EventAttendancesController < ApplicationController
  STATUSES = { "0" => 0, "going" => 0, "1" => 1, "maybe" => 1, "2" => 2, "not_going" => 2 }.freeze

  before_action :authenticate_user!
  before_action :set_event

  def update
    return deny_event_access unless Event.visible_to(current_user).exists?(@event.id)
    return deny_access("Hosts cannot RSVP to their own event.") if @event.user_id == current_user.id

    status = STATUSES[params.permit(:status)[:status].to_s]
    return head :unprocessable_content unless status

    rsvp = EventAttendance.new(@event).respond(current_user, status)
    return head :unprocessable_content unless rsvp

    respond_to do |format|
      format.html { redirect_to @event, notice: "Your RSVP was saved.", status: :see_other }
      format.json { render json: rsvp, only: %i[ id status admission_state ] }
    end
  end

  def approve
    return deny_event_access unless @event.user_id == current_user.id
    return head :unprocessable_content unless params[:admission_state] == "confirmed"

    rsvp = @event.event_rsvps.find(params.expect(:id))
    return head :unprocessable_content unless EventAttendance.new(@event).approve(rsvp)

    render json: rsvp, only: %i[ id status admission_state ]
  end

  private

  def set_event
    @event = Event.find(params.expect(:event_id))
  end
end
