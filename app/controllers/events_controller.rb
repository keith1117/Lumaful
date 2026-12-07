class EventsController < ApplicationController
  before_action :set_event, only: %i[ show edit update destroy ]
  before_action :require_event_visibility, only: :show
  before_action :require_restricted_event_owner, only: %i[ edit destroy ]
  before_action :require_event_host, only: :update

  # GET /events or /events.json
  def index
    @events = Event.visible_to(current_user)
  end

  # GET /events/1 or /events/1.json
  def show
    @going_attendees = @event.going_attendees if current_user
    @show_rsvp_panel = @event.accepts_rsvp_from?(current_user)
    @current_rsvp = @event.event_rsvps.find_by(user: current_user) if @show_rsvp_panel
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
        EventReminderJob.schedule(@event)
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
    updated = @event.with_lock do
      @event.assign_attributes(event_params.except(:user_id))
      @notice_recipients = notification_recipient_ids
      @event.save
    end
    if updated
      EventNotificationJob.event_changed(@event, @notice_recipients)
      EventReminderJob.schedule(@event) if @event.saved_change_to_starts_at? || @event.saved_change_to_status?
    end

    respond_to do |format|
      if updated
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
      deny_event_access unless Event.visible_to(current_user).exists?(@event.id)
    end

    def require_restricted_event_owner
      return if @event.public_event? || @event.user_id == current_user&.id

      deny_event_access
    end

    def require_event_host
      deny_event_access unless @event.user_id == current_user&.id
    end

    def notification_recipient_ids
      confirmed = @event.event_rsvps.confirmed
      if @event.will_save_change_to_status? && @event.canceled?
        confirmed.includes(:user).filter_map do |rsvp|
          rsvp.user_id if Event.visible_to(rsvp.user).exists?(@event.id)
        end
      else
        confirmed.pluck(:user_id)
      end
    end

    # Only allow a list of trusted parameters through.
    def event_params
      params.expect(event: [ :title, :user_id, :starts_at, :location, :visibility, :description,
        :status, :ends_at, :capacity, :approval_required ])
    end
end
