class ApplicationController < ActionController::Base
  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  # Changes to the importmap will invalidate the etag for HTML responses
  stale_when_importmap_changes

  private

  def deny_access(message)
    if request.format.json?
      render json: { error: message }, status: :forbidden
    else
      render plain: message, status: :forbidden
    end
  end

  def deny_event_access
    return authenticate_user! unless current_user

    render plain: "You do not have access to this event.", status: :forbidden
  end
end
