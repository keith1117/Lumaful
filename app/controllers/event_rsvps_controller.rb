class EventRsvpsController < ApplicationController
  before_action :authenticate_user!, only: %i[ new create edit update destroy ]
  before_action :set_event_rsvp, only: %i[ show edit update destroy ]
  before_action :require_rsvp_owner, only: %i[ edit update destroy ]

  # GET /event_rsvps or /event_rsvps.json
  def index
    @event_rsvps = EventRsvp.all
  end

  # GET /event_rsvps/1 or /event_rsvps/1.json
  def show
  end

  # GET /event_rsvps/new
  def new
    @event_rsvp = current_user.event_rsvps.build
  end

  # GET /event_rsvps/1/edit
  def edit
  end

  # POST /event_rsvps or /event_rsvps.json
  def create
    @event_rsvp = current_user.event_rsvps.build(event_id: event_rsvp_params[:event_id])

    respond_to do |format|
      if save_response
        format.html { redirect_to @event_rsvp, notice: "Event rsvp was successfully created." }
        format.json { render :show, status: :created, location: @event_rsvp }
      else
        format.html { render :new, status: :unprocessable_content }
        format.json { render json: @event_rsvp.errors, status: :unprocessable_content }
      end
    end
  end

  # PATCH/PUT /event_rsvps/1 or /event_rsvps/1.json
  def update
    respond_to do |format|
      if save_response
        format.html { redirect_to @event_rsvp, notice: "Event rsvp was successfully updated.", status: :see_other }
        format.json { render :show, status: :ok, location: @event_rsvp }
      else
        format.html { render :edit, status: :unprocessable_content }
        format.json { render json: @event_rsvp.errors, status: :unprocessable_content }
      end
    end
  end

  # DELETE /event_rsvps/1 or /event_rsvps/1.json
  def destroy
    EventAttendance.new(@event_rsvp.event).withdraw(@event_rsvp)

    respond_to do |format|
      format.html { redirect_to event_rsvps_path, notice: "Event rsvp was successfully destroyed.", status: :see_other }
      format.json { head :no_content }
    end
  end

  private
    # Use callbacks to share common setup or constraints between actions.
    def set_event_rsvp
      @event_rsvp = EventRsvp.find(params.expect(:id))
    end

    def require_rsvp_owner
      deny_access("You can only change your own RSVP.") unless @event_rsvp.user_id == current_user.id
    end

    def save_response
      event = @event_rsvp.event
      status = EventRsvp.response_status(event_rsvp_params[:status])
      if status && event && event.user_id != current_user.id && Event.visible_to(current_user).exists?(event.id)
        saved = EventAttendance.new(event).respond(current_user, status)
        if saved
          @event_rsvp = saved
          return true
        end
      end

      @event_rsvp.errors.add(:base, "Choose a valid response for an event that accepts RSVPs.")
      false
    end

    # Only allow a list of trusted parameters through.
    def event_rsvp_params
      params.expect(event_rsvp: [ :event_id, :status ])
    end
end
