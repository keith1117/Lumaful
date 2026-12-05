module EventsHelper
  # Google Maps directions to the venue: the coordinates when the event has
  # them, otherwise the address text. Nil when there is nowhere to go.
  def directions_url(event)
    return if event.online?

    destination = event.mappable? ? "#{event.latitude.to_f},#{event.longitude.to_f}" : event.location.presence
    return unless destination

    "https://www.google.com/maps/dir/?#{{ api: 1, destination: destination }.to_query}"
  end
end
