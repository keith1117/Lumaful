module EventsHelper
  # Google Maps directions to the venue: the coordinates when the event has
  # them, otherwise the address text. Nil when there is nowhere to go.
  def directions_url(event)
    return if event.online?

    destination = event.mappable? ? "#{event.latitude.to_f},#{event.longitude.to_f}" : event.location.presence
    return unless destination

    "https://www.google.com/maps/dir/?#{{ api: 1, destination: destination }.to_query}"
  end

  # Pin data for the events map's Stimulus controller.
  def event_map_pins(events)
    events.map do |event|
      { title: event.title, date: l(event.starts_at, format: :long), url: event_path(event),
        latitude: event.latitude.to_f, longitude: event.longitude.to_f }
    end
  end

  def unmapped_events_note(count)
    return if count.zero?

    count == 1 ? "1 listed event isn't on the map." : "#{count} listed events aren't on the map."
  end
end
