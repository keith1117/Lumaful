class EventsController < ApplicationController
  before_action :authenticate_user!, except: %i[ index show ]
  before_action :set_event, only: %i[ show edit update cancel ]
  before_action :require_event_visibility, only: :show
  before_action :require_cancelable, only: :cancel
  before_action :require_editable, only: %i[ edit update ]

  # GET /events or /events.json
  def index
    @events = Event.visible_to(current_user)
    # Map view shows the pins, the list view uses the search filters. The JSON API stays the same.
    if params[:view] == "map"
      @map_events = @events.mappable.order(:starts_at)
      @unmapped_count = @events.count - @map_events.count
    elsif request.format.html?
      @recommended_events = current_user&.recommended_events
      @events = @events.discover(query: params[:q], category: params[:category], location: params[:location])
    end
  end

  # GET /events/1 or /events/1.json
  def show
    @going_attendees = @event.going_attendees if current_user
    @my_rsvp = current_user.event_rsvps.find_by(event: @event) if current_user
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
    @event = current_user.events.new(event_params)

    respond_to do |format|
      if @event.save
        EventReminderJob.schedule(@event)
        format.html { redirect_to @event, notice: "Event was successfully created.", flash: geocoding_flash }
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
      @event.assign_attributes(event_params)
      @notice_recipients = notification_recipient_ids
      @event.save
    end
    if updated
      EventNotificationJob.event_changed(@event, @notice_recipients)
      EventReminderJob.schedule(@event) if @event.saved_change_to_starts_at? || @event.saved_change_to_status?
    end

    respond_to do |format|
      if updated
        format.html { redirect_to @event, notice: "Event was successfully updated.", flash: geocoding_flash, status: :see_other }
        format.json { render :show, status: :ok, location: @event }
      else
        format.html { render :edit, status: :unprocessable_content }
        format.json { render json: @event.errors, status: :unprocessable_content }
      end
    end
  end

  # PATCH /events/1/cancel
  def cancel
    @event.with_lock do
      @event.cancel
      @notice_recipients = notification_recipient_ids
      @event.save!
    end
    EventNotificationJob.event_changed(@event, @notice_recipients)

    redirect_to @event, notice: t("events.canceled"), status: :see_other
  end

  private
    # Use callbacks to share common setup or constraints between actions.
    def set_event
      @event = Event.find(params.expect(:id))
    end

    # Visitors on the website get sent to sign in, since the event might be
    # visible once they do. JSON requests keep the normal 401/403.
    def require_event_visibility
      return if Event.visible_to(current_user).exists?(@event.id)

      if current_user.nil? && request.format.html?
        redirect_to new_user_session_path, alert: t("events.sign_in_to_view")
      elsif current_user && @event.visibility_school_only? && !current_user.school_verified?
        deny_access(t("events.verify_school_to_view"))
      else
        deny_event_access
      end
    end

    def require_cancelable
      deny_management unless @event.cancelable_by?(current_user)
    end

    def require_editable
      deny_management unless @event.editable_by?(current_user)
    end

    def deny_management
      message = t("events.not_authorized")
      if request.format.json?
        deny_access(message)
      else
        redirect_to events_path, alert: message, status: :see_other
      end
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
      params.expect(event: [ :title, :starts_at, :ends_at, :location, :visibility, :description, :online,
        :capacity, :approval_required, :graphic, :category ])
    end

    # Tells the host where the address landed on the map, or warns them when
    # the geocoder couldn't place it. Nothing when the address wasn't geocoded.
    def geocoding_flash
      case @event.geocode_result
      when :found then { location: t("events.map.mapped_to", place: @event.geocoding.place_name) }
      when :not_found then { alert: t("events.map.address_not_found") }
      else {}
      end
    end
end
