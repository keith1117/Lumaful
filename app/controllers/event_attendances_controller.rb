class EventAttendancesController < ApplicationController
  before_action :authenticate_user!
  before_action :set_event

  def update
    return deny_event_access unless Event.visible_to(current_user).exists?(@event.id)
    return deny_access("Hosts cannot RSVP to their own event.") if @event.user_id == current_user.id

    status = EventRsvp.response_status(params.permit(:status)[:status])
    return head :unprocessable_content unless status

    already_responded = @event.event_rsvps.exists?(user: current_user)
    rsvp = EventAttendance.new(@event).respond(current_user, status)
    return head :unprocessable_content unless rsvp

    respond_to do |format|
      format.html { redirect_to @event, notice: rsvp_notice(rsvp, already_responded), status: :see_other }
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

  def rsvp_notice(rsvp, already_responded)
    case rsvp.admission_state
    when "waitlisted" then t("rsvps.waitlisted")
    when "pending" then t("rsvps.pending")
    else
      if already_responded then t("rsvps.updated")
      elsif rsvp.status == EventRsvp::GOING then t("rsvps.going")
      else t("rsvps.saved")
      end
    end
  end

  def set_event
    @event = Event.find(params.expect(:event_id))
  end
end
