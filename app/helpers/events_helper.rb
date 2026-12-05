module EventsHelper
  def event_status_tag(event)
    return tag.span("Canceled") if event.canceled?

    tag.span("Ended") if event.ends_at && event.ends_at <= Time.current
  end
end
