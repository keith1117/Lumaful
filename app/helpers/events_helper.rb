module EventsHelper
  def event_visibility_options
    [ [ "Public", "public" ], [ "Private", "private" ], [ "School only", "school_only" ] ]
  end

  EVENT_PLACEHOLDER_GRAPHIC = "event-placeholder.svg".freeze

  def event_graphic_tag(event)
    source = event.graphic.attached? ? event.graphic : EVENT_PLACEHOLDER_GRAPHIC
    image_tag source, alt: "Graphic for #{event.title}", width: 320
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
