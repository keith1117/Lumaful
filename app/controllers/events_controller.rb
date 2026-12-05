class EventsController < ApplicationController
  before_action :set_event, only: %i[ show edit update destroy ]
  before_action :require_event_visibility, only: :show
  before_action :require_restricted_event_owner, only: %i[ edit update destroy ]

  # GET /events or /events.json
  def index
    @events = Event.visible_to(current_user)
  end

  # GET /events/1 or /events/1.json
  def show
  end

  # GET /events/new
  def new
    @event = Event.new
  end

  # GET /events/1/edit
  def edit
  end

  # POST /events or /events.json
  def create
    @event = Event.new(event_params)

    respond_to do |format|
      if @event.save
        format.html { redirect_to @event, notice: "Event was successfully created." }
        format.json { render :show, status: :created, location: @event }
      else
        format.html { render :new, status: :unprocessable_content }
        format.json { render json: @event.errors, status: :unprocessable_content }
      end
    end
  end

  # PATCH/PUT /events/1 or /events/1.json
  def update
    respond_to do |format|
      if @event.update(event_params)
        format.html { redirect_to @event, notice: "Event was successfully updated.", status: :see_other }
        format.json { render :show, status: :ok, location: @event }
      else
        format.html { render :edit, status: :unprocessable_content }
        format.json { render json: @event.errors, status: :unprocessable_content }
      end
    end
  end

  # DELETE /events/1 or /events/1.json
  def destroy
    @event.destroy!

    respond_to do |format|
      format.html { redirect_to events_path, notice: "Event was successfully destroyed.", status: :see_other }
      format.json { head :no_content }
    end
  end

  private
    # Use callbacks to share common setup or constraints between actions.
    def set_event
      @event = Event.find(params.expect(:id))
    end

    def require_event_visibility
      return if Event.visible_to(current_user).exists?(@event.id)
      return authenticate_user! unless current_user

      render plain: "You do not have access to this event.", status: :forbidden
    end

    def require_restricted_event_owner
      return if @event.public_event? || @event.user_id == current_user&.id
      return authenticate_user! unless current_user

      render plain: "You do not have access to this event.", status: :forbidden
    end

    # Only allow a list of trusted parameters through.
    def event_params
      params.expect(event: [ :title, :user_id, :starts_at, :location, :visibility ])
    end
end
