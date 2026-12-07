class NotificationPreferencesController < ApplicationController
  before_action :authenticate_user!

  def edit
    @preference = NotificationPreference.for(current_user)
    respond_to do |format|
      format.html
      format.json { render json: public_settings }
    end
  end

  def update
    settings = params.expect(notification_preference: [ :user_id, :reminders_enabled, :sms_consent,
      :email_address, :phone_number, channels: [] ])
    owner = settings.delete(:user_id)
    return deny_access("You can only change your own notification preferences.") if owner && owner.to_s != current_user.id.to_s

    saved = current_user.with_lock do
      @preference = NotificationPreference.for(current_user)
      @preference.update(settings)
    end
    if saved
      respond_to do |format|
        format.html { redirect_to edit_notification_preference_path, notice: "Notification preferences saved.", status: :see_other }
        format.json { render json: public_settings }
      end
    else
      respond_to do |format|
        format.html { render :edit, status: :unprocessable_content }
        format.json { render json: { errors: @preference.errors.full_messages }, status: :unprocessable_content }
      end
    end
  end

  private

  def public_settings
    @preference.as_json(only: %i[ channels reminders_enabled sms_consent email_address phone_number ])
  end
end
