class EventReminderJob < ApplicationJob
  def self.schedule(event)
    due_at = event.reminder_due_at
    return unless event.published? && due_at && due_at >= Time.current

    set(wait_until: due_at).perform_later(event.id, event.starts_at.utc.iso8601(6))
  end

  def perform(event_id, scheduled_start)
    event = Event.find_by(id: event_id)
    return unless event&.published? && event.starts_at&.future?
    return unless event.starts_at == Time.iso8601(scheduled_start) && event.reminder_due_at <= Time.current

    EventNotificationJob.perform_later(event_id: event.id, notification_type: "reminder",
      recipient_ids: event.event_rsvps.confirmed.pluck(:user_id), scheduled_start: event.starts_at)
  end
end
