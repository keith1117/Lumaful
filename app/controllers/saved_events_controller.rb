class SavedEventsController < ApplicationController
  before_action :authenticate_user!

  def index
    @saved_events = current_user.saved_events.includes(:event)
      .where(event: Event.where(visibility: Event::PUBLIC_VISIBILITY))
  end

  def create
    event = Event.find(params.expect(:event_id))
    return head :forbidden unless event.public_event?

    current_user.saved_events.create!(event: event)
    redirect_to event, notice: "Event saved.", status: :see_other
  end
end
