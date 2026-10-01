class EventRsvpsController < ApplicationController
  before_action :set_event_rsvp, only: %i[ show edit update destroy ]

  # GET /event_rsvps or /event_rsvps.json
  def index
    @event_rsvps = EventRsvp.all
  end

  # GET /event_rsvps/1 or /event_rsvps/1.json
  def show
  end

  # GET /event_rsvps/new
  def new
    @event_rsvp = EventRsvp.new
  end

  # GET /event_rsvps/1/edit
  def edit
  end

  # POST /event_rsvps or /event_rsvps.json
  def create
    @event_rsvp = EventRsvp.new(event_rsvp_params)

    respond_to do |format|
      if @event_rsvp.save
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
      if @event_rsvp.update(event_rsvp_params)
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
    @event_rsvp.destroy!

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

    # Only allow a list of trusted parameters through.
    def event_rsvp_params
      params.expect(event_rsvp: [ :event_id, :user_id, :status ])
    end
end
