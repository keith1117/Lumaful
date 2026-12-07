class NotificationsController < ApplicationController
  before_action :authenticate_user!
  before_action :set_owned_notification, only: %i[ show update ]

  def index
    @notifications = current_user.notifications.includes(:event, :deliveries).order(created_at: :desc, id: :desc).load
    @visible_event_ids = Event.visible_to(current_user).where(id: @notifications.map(&:event_id)).pluck(:id).to_set
    @in_app = NotificationPreference.for(current_user).channels.include?("in_app")
    @unread_count = @notifications.count { |notification| @in_app && visible?(notification) && notification.unread_in_app? }

    respond_to do |format|
      format.html
      format.json { render json: @notifications.map { |notification| notification_json(notification) } }
    end
  end

  def show
    @visible_event_ids = Event.visible_to(current_user).where(id: @notification.event_id).pluck(:id).to_set
    respond_to do |format|
      format.html
      format.json { render json: notification_json(@notification) }
    end
  end

  def update
    return head :unprocessable_content unless [ true, "true", "1" ].include?(params[:read])

    @notification.with_lock do
      @notification.update!(read_at: Time.current) unless @notification.read_at
    end
    respond_to do |format|
      format.html { redirect_to notifications_path, status: :see_other }
      format.json { render json: { id: @notification.id, read_at: @notification.read_at } }
    end
  end

  private

  def set_owned_notification
    @notification = Notification.includes(:event, :deliveries).find(params.expect(:id))
    deny_access("You can only access your own notifications.") if @notification.user_id != current_user.id
  end

  def visible?(notification)
    @visible_event_ids.include?(notification.event_id)
  end

  def notification_json(notification)
    details = notification.as_json(only: %i[ id notification_type created_at read_at ])
    details["deliveries"] = notification.deliveries.as_json(only: %i[ channel status ])
    if visible?(notification)
      details["body"] = notification.body
      details["event"] = notification.event.as_json(only: %i[ id title starts_at location ])
    else
      details["body"] = Notification::UNAVAILABLE
    end
    details
  end
end
