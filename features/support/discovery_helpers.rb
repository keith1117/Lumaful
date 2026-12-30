# Shared helpers for discovery and matching features: users, sign-in, and
# events. Feature-specific helpers live in that feature's step definitions.
#
# Every helper is prefixed with `discovery_` so it cannot collide with helpers
# from other team members once all feature branches are merged.
module DiscoveryBddHelpers
  DISCOVERY_PASSWORD = "LumafulPass123!".freeze

  # The events table stores visibility as an integer until an enum is added.
  DISCOVERY_VISIBILITIES = { "public" => 0, "private" => 1 }.freeze

  def discovery_user(name)
    email = "#{name.parameterize}@campus.test"
    User.find_by(email: email) || User.create!(name: name, email: email, password: DISCOVERY_PASSWORD)
  end

  def discovery_host
    discovery_user("Morgan Host")
  end

  # Signs in through the sign-in form, the same way a real student would.
  # Starts a fresh session first so a scenario can switch to another student.
  def discovery_sign_in(name)
    @discovery_current_user = discovery_user(name)
    Capybara.reset_session!
    visit new_user_session_path
    fill_in "Email", with: @discovery_current_user.email
    fill_in "Password", with: DISCOVERY_PASSWORD
    click_button "Log in"
  end

  def discovery_current_user
    @discovery_current_user || raise("No one is signed in. Use 'Given I am signed in to Lumaful as ...' first.")
  end

  def discovery_visibility(name)
    Event.respond_to?(:visibilities) ? name : DISCOVERY_VISIBILITIES.fetch(name)
  end

  # Creates an event. A negative days_from_now makes an event in the past.
  def discovery_event(title:, category: nil, location: "Brooklyn", visibility: "public",
                days_from_now: 3, description: nil)
    event = Event.new(title: title, user: discovery_host, location: location, category: category,
                      description: description, visibility: discovery_visibility(visibility),
                      starts_at: days_from_now.to_i.days.from_now.change(hour: 18))
    event.save!(validate: days_from_now.to_i >= 0)
    discovery_seeded_titles << title
    event
  end

  def discovery_find_event(title)
    Event.find_by!(title: title)
  end

  def discovery_seeded_titles
    @discovery_seeded_titles ||= []
  end

  # Splits "Tech, Music" into ["Tech", "Music"].
  def discovery_list(text)
    text.split(",").map(&:strip).reject(&:empty?)
  end
end

World(DiscoveryBddHelpers)

# Some fixtures add columns to users and events and then roll them back, which
# leaves Postgres with saved query plans for the old columns. Clearing them
# before my scenarios stops "cached plan must not change result type" errors.
Before("@discovery") do
  ActiveRecord::Base.connection.clear_cache!
end
