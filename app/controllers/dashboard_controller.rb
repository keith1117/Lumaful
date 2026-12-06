class DashboardController < ApplicationController
  RSVP_LABELS = { 0 => "Going", 1 => "Maybe" }.freeze

  def show
    member = current_user if respond_to?(:current_user, true)
    unless member
      return authenticate_user! if respond_to?(:authenticate_user!, true)

      return head :unauthorized
    end

    @hosted_events = member.events.order(:starts_at, :id)
    @attending_rsvps = member.event_rsvps.joins(:event).includes(:event)
      .where(status: RSVP_LABELS.keys, event: visible_events(member).where(starts_at: Time.current..))
      .order("events.starts_at", "events.id", :id)
    @rsvp_labels = RSVP_LABELS
  end

  private
    def visible_events(member)
      return Event.visible_to(member) if Event.respond_to?(:visible_to)

      Event.where(visibility: 0)
    end
end
