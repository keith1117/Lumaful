class BuddyRequestsController < ApplicationController
  include VisibleEvent

  # POST /events/:event_id/buddy_requests
  def create
    receiver = User.find(params.expect(:receiver_id))
    buddy_request = @event.buddy_requests.new(sender: current_user, receiver: receiver)

    if buddy_request.save
      redirect_to event_buddies_path(@event), notice: "Buddy request sent to #{receiver.name}."
    else
      refuse_request(receiver)
    end
  # Two requests for the same pair at the same moment both pass validation, and
  # the database index stops the second one.
  rescue ActiveRecord::RecordNotUnique
    refuse_request(receiver)
  end

  # PATCH /events/:event_id/buddy_requests/:id
  # Only the person who got the request can accept or decline it, and only once.
  def update
    buddy_request = @event.buddy_requests.find(params.expect(:id))
    return deny_access("Only the person who got this request can answer it.") unless buddy_request.receiver == current_user

    sender_name = buddy_request.sender.name
    if buddy_request.answer(params[:status])
      notice = buddy_request.accepted? ? "You and #{sender_name} are now buddies." : "Buddy request from #{sender_name} declined."
      redirect_to event_buddies_path(@event), notice: notice
    else
      redirect_to event_buddies_path(@event), alert: "That buddy request can't be changed."
    end
  end

  private
    def refuse_request(receiver)
      redirect_to event_buddies_path(@event), alert: "You can't send a buddy request to #{receiver.name}."
    end
end
