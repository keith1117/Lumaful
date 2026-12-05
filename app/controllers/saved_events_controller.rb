class SavedEventsController < ApplicationController
  before_action :authenticate_user!

  def index
    @saved_events = SavedEvent.where(user: current_user).joins(:event)
      .where(events: { visibility: 0 }).includes(:event)
  end

  def create
    event = Event.find(params.expect(:event_id))
    return head :forbidden unless event.visibility == 0

    SavedEvent.create!(user: current_user, event: event)
    redirect_to event, notice: "Event saved.", status: :see_other
  end
end
