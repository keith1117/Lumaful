# For controllers nested under an event (/events/:event_id/...). Makes sure
# someone is signed in, loads the event, and blocks anyone who can't see it.
module VisibleEvent
  extend ActiveSupport::Concern

  included do
    before_action :authenticate_user!
    before_action :set_visible_event
  end

  private
    def set_visible_event
      @event = Event.find(params.expect(:event_id))
      deny_event_access unless Event.visible_to(current_user).exists?(@event.id)
    end
end
