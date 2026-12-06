class DashboardController < ApplicationController
  def show
    member = current_user if respond_to?(:current_user, true)
    unless member
      return authenticate_user! if respond_to?(:authenticate_user!, true)

      return head :unauthorized
    end

    @dashboard = UserDashboard.new(member)
    @hosted_events = @dashboard.hosted_events.load
    @attending_rsvps = @dashboard.attending_rsvps.load
  end
end
