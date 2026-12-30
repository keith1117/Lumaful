class EventNotificationMessage
  CHANGE_LABELS = { "title" => "Title", "starts_at" => "Start time", "location" => "Location" }.freeze

  def self.details(event)
    {
      "title" => event.title,
      "starts_at" => event.starts_at&.in_time_zone("America/New_York")&.strftime("%B %-d, %Y at %-I:%M %p"),
      "location" => event.location
    }
  end

  def self.body(type, details, changes)
    title = details.fetch("title")
    summary = [
      details["starts_at"].presence && "Starts: #{details['starts_at']}.",
      details["location"].presence && "Location: #{details['location']}."
    ].compact.join(" ")
    case type
    when "registration_confirmation"
      "Your RSVP for #{title} is confirmed. #{summary}".strip
    when "event_cancellation"
      "#{title} was canceled."
    when "event_update"
      changes_text = changes.keys.filter_map do |key|
        label = CHANGE_LABELS[key.to_s]
        "#{label} changed to #{details[key.to_s]}." if label
      end
      ([ "Event update for #{title}." ] + changes_text + [ summary ]).join(" ").strip
    when "reminder"
      "Reminder for #{title}. #{summary}".strip
    end
  end
end
