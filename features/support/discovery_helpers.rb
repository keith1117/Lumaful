# Shared helpers for discovery and matching features: users, sign-in, and
# events. Feature-specific helpers live in that feature's step definitions.
#
# Every helper is prefixed with `discovery_` so it cannot collide with helpers
# from other team members once all feature branches are merged.
#
# Until the models and pages in the design docs exist, steps that use these
# helpers fail with errors that name the missing piece. That is the expected
# red state for this BDD stage.
module DiscoveryBddHelpers
  DISCOVERY_PASSWORD = "LumafulPass123!".freeze

  # The events table stores visibility as an integer until an enum is added.
  DISCOVERY_VISIBILITIES = { "public" => 0, "private" => 1 }.freeze

  def discovery_user(name)
    email = "#{name.parameterize}@campus.test"
    User.find_by(email: email) || begin
      user = User.new(name: name, email: email)
      if user.respond_to?(:password=)
        user.password = DISCOVERY_PASSWORD
        user.password_confirmation = DISCOVERY_PASSWORD if user.respond_to?(:password_confirmation=)
      end
      user.save!
      user
    end
  end

  def discovery_host
    discovery_user("Morgan Host")
  end

  # Signs in through the sign-in form, the same way a real student would.
  #
  # Sign-in is built by User Account Registration. Until it exists, set
  # BDD_SKIP_MISSING_SIGN_IN=1 to continue past this step and see each
  # scenario's own failure. The flag has no effect once the route exists.
  def discovery_sign_in(name)
    @discovery_current_user = discovery_user(name)
    unless discovery_sign_in_built?
      return if ENV["BDD_SKIP_MISSING_SIGN_IN"].present?

      raise "Sign-in is not built yet (no new_user_session_path). " \
            "Set BDD_SKIP_MISSING_SIGN_IN=1 to continue as #{name} without a session."
    end

    visit new_user_session_path
    fill_in "Email", with: @discovery_current_user.email
    fill_in "Password", with: DISCOVERY_PASSWORD
    click_button "Log in"
  end

  def discovery_sign_in_built?
    Rails.application.routes.url_helpers.respond_to?(:new_user_session_path)
  end

  def discovery_current_user
    @discovery_current_user || raise("No one is signed in. Use 'Given I am signed in to Lumaful as ...' first.")
  end

  def discovery_visibility(name)
    Event.respond_to?(:visibilities) ? name : DISCOVERY_VISIBILITIES.fetch(name)
  end

  # Creates an event. `category` and `description` are new Event attributes
  # from docs/event_discovery.md. They are set once the columns exist, so the
  # scenarios fail on the missing search and filter UI, not on setup.
  def discovery_event(title:, category: nil, location: "Brooklyn", visibility: "public",
                days_from_now: 3, description: nil)
    event = Event.new(title: title, user: discovery_host, location: location,
                      starts_at: days_from_now.to_i.days.from_now.change(hour: 18),
                      visibility: discovery_visibility(visibility))
    event.category = category if category && event.respond_to?(:category=)
    event.description = description if description && event.respond_to?(:description=)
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
