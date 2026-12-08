class UserDashboard
  ATTENDING_STATUSES = [ EventRsvp::GOING, EventRsvp::MAYBE ].freeze

  def initialize(member)
    @member = member
  end

  def hosted_events
    @member.events.order(:starts_at, :id)
  end

  def attending_rsvps
    upcoming_events = Event.visible_to(@member).where(starts_at: Time.current..)

    @member.event_rsvps.joins(:event).includes(:event)
      .where(status: ATTENDING_STATUSES, event: upcoming_events)
      .order("events.starts_at", "events.id", :id)
  end
end
