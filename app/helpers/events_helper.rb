module EventsHelper
  # Event times are shown in New York time everywhere: details page, saved list and map.
  EVENT_TIME_ZONE = "America/New_York".freeze
  EVENT_TIME_FORMAT = "%B %-d, %Y at %-I:%M %p".freeze

  def event_visibility_options
    [ [ "Public", "public" ], [ "Private", "private" ], [ "School only", "school_only" ] ]
  end

  EVENT_PLACEHOLDER_GRAPHIC = "event-placeholder.svg".freeze

  def event_graphic_tag(event)
    source = event.graphic.attached? ? event.graphic : EVENT_PLACEHOLDER_GRAPHIC
    image_tag source, alt: "Graphic for #{event.title}", width: 320
  end

  def rsvp_counts_text(event)
    counts = event.rsvp_counts
    "#{counts[:going]} Going · #{counts[:maybe]} Maybe"
  end

  def event_time_tag(time)
    return unless time

    time_tag time.in_time_zone(EVENT_TIME_ZONE), format: EVENT_TIME_FORMAT
  end

  def event_time_text(time)
    return unless time

    time.in_time_zone(EVENT_TIME_ZONE).strftime(EVENT_TIME_FORMAT)
  end

  def event_status_tag(event)
    return tag.span("Canceled") if event.canceled?

    tag.span("Ended") if event.ends_at && event.ends_at <= Time.current
  end

  # Google Maps directions to the venue: the coordinates when the event has
  # them, otherwise the address text. Nil when there is nowhere to go.
  def directions_url(event)
    return if event.online?

    destination = event.mappable? ? "#{event.latitude.to_f},#{event.longitude.to_f}" : event.location.presence
    return unless destination

    "https://www.google.com/maps/dir/?#{{ api: 1, destination: destination }.to_query}"
  end

  # The browser's Mapbox GL token: a public pk. token (MAPBOX_PUBLIC_TOKEN),
  # separate from the server's geocoding token so that one never reaches the page.
  def mapbox_public_token
    ENV["MAPBOX_PUBLIC_TOKEN"].presence || Rails.application.credentials.dig(:mapbox, :public_token)
  end

  # Credit for the OpenStreetMap data the event coordinates come from (ODbL).
  def openstreetmap_credit
    tag.p(class: "map-credit") do
      safe_join([ "Locations: ", link_to("© OpenStreetMap contributors", "https://www.openstreetmap.org/copyright",
                                         target: "_blank", rel: "noopener") ])
    end
  end

  # Pin data for the events map's Stimulus controller.
  def event_map_pins(events)
    events.map do |event|
      { title: event.title, date: event_time_text(event.starts_at), url: event_path(event),
        latitude: event.latitude.to_f, longitude: event.longitude.to_f }
    end
  end

  def unmapped_events_note(count)
    t("events.map.unmapped_note", count: count) if count.positive?
  end
end
