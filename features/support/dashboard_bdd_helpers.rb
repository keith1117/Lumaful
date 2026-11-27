require "minitest/assertions"

module DashboardBddFixtures
  VISIBILITIES = { "public" => 0, "private" => 1 }.freeze
  RSVP_STATUSES = { "Going" => :going, "Maybe" => :maybe, "Can't Go" => :not_going }.freeze
  FALLBACK_RSVP_STATUSES = { going: 0, maybe: 1, not_going: 2 }.freeze

  def self.member_states
    Thread.current[:dashboard_bdd_member_states] ||= {}
  end

  attr_writer :assertions

  def assertions
    @assertions ||= 0
  end

  def dashboard_member(name)
    email = "#{name.parameterize}@example.test"
    User.find_by(email: email) || User.create!(name: name, email: email)
  end

  def dashboard_event(title, owner: dashboard_member("Morgan Host"), day: 10, hour: 12, visibility: "public", **fields)
    date = Date.current + day
    visible_as = Event.respond_to?(:visibilities) ? visibility : VISIBILITIES.fetch(visibility)
    Event.create!(title: title, user: owner, starts_at: Time.zone.local(date.year, date.month, date.day, hour),
                  location: "Campus Center", visibility: visible_as, **fields)
  end

  def dashboard_rsvp(title, response, user:)
    status = RSVP_STATUSES.fetch(response)
    value = EventRsvp.respond_to?(:statuses) ? status : FALLBACK_RSVP_STATUSES.fetch(status)
    EventRsvp.create!(event: Event.find_by!(title: title), user: user, status: value)
  end
end

# Only Cucumber loads these adapters. They supply inputs to future Rails
# controllers while sign-in, subscription, and notification data are developed.
module DashboardBddIdentity
  def current_user
    fixture_id = request.headers["X-Dashboard-Bdd-Member"]
    return User.find(fixture_id) if fixture_id.present?

    super if defined?(super)
  end
end

module DashboardBddMemberState
  def premium?
    state = DashboardBddFixtures.member_states[id]
    return state[:premium] if state&.key?(:premium)

    defined?(super) ? super : false
  end

  def sms_notifications_enabled?
    state = DashboardBddFixtures.member_states[id]
    return state[:sms_enabled] if state&.key?(:sms_enabled)

    defined?(super) ? super : false
  end

  def phone_number
    state = DashboardBddFixtures.member_states[id]
    return state[:phone_number] if state&.key?(:phone_number)

    super if defined?(super)
  end
end

ApplicationController.prepend(DashboardBddIdentity)
ApplicationController.helper_method(:current_user)
User.prepend(DashboardBddMemberState)

World(Minitest::Assertions, DashboardBddFixtures)

After("@dashboard_bdd") do
  Thread.current[:dashboard_bdd_member_states] = nil
end
