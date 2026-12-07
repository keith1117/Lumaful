class EventNotificationJob < ApplicationJob
  def self.confirm_attendance(rsvp)
    perform_later(event_id: rsvp.event_id, notification_type: "registration_confirmation",
      recipient_ids: [ rsvp.user_id ], event_details: EventNotificationMessage.details(rsvp.event))
  end

  def self.event_changed(event, recipient_ids)
    return if recipient_ids.empty?

    changes = event.saved_changes.slice(*EventNotificationMessage::CHANGE_LABELS.keys)
    type = if event.saved_change_to_status? && event.canceled?
      "event_cancellation"
    elsif event.published? && changes.any?
      "event_update"
    end
    return unless type

    perform_later(event_id: event.id, notification_type: type, recipient_ids: recipient_ids,
      changes: changes, event_details: EventNotificationMessage.details(event))
  end

  def perform(event_id:, notification_type:, recipient_ids:, changes: {}, event_details: nil, scheduled_start: nil)
    event = Event.find_by(id: event_id)
    return unless event

    body = EventNotificationMessage.body(notification_type, event_details || EventNotificationMessage.details(event), changes)
    return unless body

    source_key = scheduled_start ? Notification.reminder_source_key(scheduled_start) : job_id
    identity = { event: event, notification_type: notification_type, source_key: source_key, scheduled_start: scheduled_start }
    User.where(id: recipient_ids).find_each { |member| notify_member(member, identity, body) }
  end

  private

  def notify_member(member, identity, body)
    candidate = Notification.new(user: member, **identity)
    return unless candidate.eligible_for_delivery?

    preferences = NotificationPreference.for(member)
    channels = NotificationPreference::CHANNEL_LABELS.keys.select do |channel|
      preferences.channel_available?(channel, reminder: candidate.reminder?)
    end
    return if channels.empty?

    notification = member.notifications.find_or_create_by!(identity) { |entry| entry.body = body }
    channels.each do |channel|
      delivery = notification.deliveries.find_or_create_by!(channel: channel)
      NotificationDeliveryJob.perform_later(delivery.id) if delivery.ready_for_attempt? || delivery.uncertain_sms?
    end
  end
end
