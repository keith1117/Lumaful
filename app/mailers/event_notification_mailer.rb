class EventNotificationMailer < ApplicationMailer
  def event_notice(notification, address)
    mail(to: address, subject: "#{notification.notification_type.humanize}: #{notification.event.title}") do |format|
      format.text { render plain: notification.body }
    end
  end
end
