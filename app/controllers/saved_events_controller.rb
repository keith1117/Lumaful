class SavedEventsController < ApplicationController
  before_action :authenticate_user!

  def index
    @saved_events = current_user.saved_events.includes(:event)
      .where(event: Event.visible_to(current_user)).load
  end

  def create
    event = Event.find(params.expect(:event_id))
    return deny_event_access unless Event.visible_to(current_user).exists?(event.id)

    current_user.saved_events.find_or_create_by!(event: event)
    redirect_to event, notice: "Event saved.", status: :see_other
  end
end
