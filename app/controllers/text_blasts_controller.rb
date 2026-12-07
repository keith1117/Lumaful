class TextBlastsController < ApplicationController
  before_action :authenticate_user!

  def create
    event = Event.find(params.expect(:event_id))
    return deny_access("Only the event host can queue a text blast.") unless event.user_id == current_user.id

    return_path = event_path(event, anchor: "event-text-blast")
    message = params.expect(text_blast: [ :message ])[:message].to_s.strip
    return redirect_to return_path, alert: "Text message can't be blank.", status: :see_other if message.blank?

    recipients = eligible_recipients(event)
    if recipients.empty?
      return redirect_to return_path, notice: "No attendees can receive this text.", status: :see_other
    end

    ActiveJob.perform_all_later(recipients.map { |recipient| TextBlastDeliveryJob.new(event.id, recipient.id, message) })
    redirect_to return_path, notice: "Text blast queued.", status: :see_other
  end

  private

  def eligible_recipients(event)
    attendees = User.where(id: event.event_rsvps.confirmed.select(:user_id)).includes(:notification_preference)
    attendees.select do |attendee|
      NotificationPreference.for(attendee).channel_available?("sms") &&
        (event.public_event? || Event.visible_to(attendee).exists?(event.id))
    end
  end
end
