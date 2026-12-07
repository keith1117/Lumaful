class EventAttendancesController < ApplicationController
  before_action :set_event
  before_action :require_sign_in_to_rsvp, only: :update
  before_action :authenticate_user!, except: :update
  before_action :require_guest_access, only: :update

  def update
    status = EventRsvp.response_status(params.permit(:status)[:status])
    return head :unprocessable_content unless status

    already_responded = @event.event_rsvps.exists?(user: current_user)
    rsvp = EventAttendance.new(@event).respond(current_user, status)
    return refuse_closed_rsvp unless rsvp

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

  # Visitors on the event page are sent to sign in and brought back afterwards.
  def require_sign_in_to_rsvp
    return if user_signed_in?
    return authenticate_user! unless request.format.html?

    store_location_for(:user, event_path(@event))
    redirect_to new_user_session_path, alert: t("rsvps.sign_in_required")
  end

  # Only people who can see the event, other than its host, may RSVP.
  def require_guest_access
    unless Event.visible_to(current_user).exists?(@event.id)
      return deny_access(t("rsvps.verify_school")) if @event.visibility_school_only?

      return deny_event_access
    end
    deny_access(t("rsvps.host")) if @event.hosted_by?(current_user)
  end

  def refuse_closed_rsvp
    respond_to do |format|
      format.html { redirect_to @event, alert: t("rsvps.closed"), status: :see_other }
      format.json { head :unprocessable_content }
    end
  end

  # A spot that isn't confirmed matters more than whether the RSVP is new.
  def rsvp_notice(rsvp, already_responded)
    outcome = if rsvp.admission_state.in?(%w[ waitlisted pending ]) then rsvp.admission_state
    elsif already_responded then "updated"
    elsif rsvp.status == EventRsvp::GOING then "going"
    else "saved"
    end
    t("rsvps.#{outcome}")
  end

  def set_event
    @event = Event.find(params.expect(:event_id))
  end
end
