class DashboardController < ApplicationController
  before_action :authenticate_user!

  def show
    @dashboard = UserDashboard.new(current_user)
    @hosted_events = @dashboard.hosted_events.load
    @attending_rsvps = @dashboard.attending_rsvps.load
  end
end
