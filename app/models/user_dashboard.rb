class UserDashboard
  RSVP_LABELS = { 0 => "Going", 1 => "Maybe" }.freeze

  def initialize(member)
    @member = member
  end

  def hosted_events
    @member.events.order(:starts_at, :id)
  end

  def attending_rsvps
    upcoming_events = visible_events.where(starts_at: Time.current..)

    @member.event_rsvps.joins(:event).includes(:event)
      .where(status: RSVP_LABELS.keys, event: upcoming_events)
      .order("events.starts_at", "events.id", :id)
  end

  def response_label(rsvp)
    RSVP_LABELS.fetch(rsvp.status)
  end

  private
    def visible_events
      return Event.visible_to(@member) if Event.respond_to?(:visible_to)

      Event.where(visibility: 0)
    end
end
