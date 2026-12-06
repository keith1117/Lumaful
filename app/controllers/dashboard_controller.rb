class DashboardController < ApplicationController
  def show
    member = current_user if respond_to?(:current_user, true)
    unless member
      return authenticate_user! if respond_to?(:authenticate_user!, true)

      return head :unauthorized
    end

    @hosted_events = member.events.order(:starts_at, :id)
  end
end
