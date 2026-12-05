class SavedEventsController < ApplicationController
  before_action :authenticate_user!

  def index
    @saved_events = current_user.saved_events.includes(:event)
      .where(event: Event.visible_to(current_user))
  end

  def create
    event = Event.find(params.expect(:event_id))
    unless Event.visible_to(current_user).exists?(event.id)
      return render plain: "You do not have access to this event.", status: :forbidden
    end

    current_user.saved_events.create!(event: event)
    redirect_to event, notice: "Event saved.", status: :see_other
  end
end
