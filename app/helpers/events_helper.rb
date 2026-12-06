module EventsHelper
  def event_visibility_options
    [ [ "Public", Event::PUBLIC_VISIBILITY ], [ "Private", Event::PRIVATE_VISIBILITY ], [ "School only", Event::SCHOOL_VISIBILITY ] ]
  end

  def event_time_tag(time)
    return unless time

    time_tag time.in_time_zone("America/New_York"), format: "%B %-d, %Y at %-I:%M %p"
  end

  def event_status_tag(event)
    return tag.span("Canceled") if event.canceled?

    tag.span("Ended") if event.ends_at && event.ends_at <= Time.current
  end
end
