require "rspec/expectations"

World(RSpec::Matchers)

# Helpers shared by the event feature steps.
#
# Records are built against the Event and User design in
# docs/event-creation-management.md. Until those columns and associations
# exist, steps that use these helpers fail with errors that name the missing
# piece, which is the expected red state for this BDD stage.
module EventHelpers
  TEST_PASSWORD = "CampusPass123!".freeze
  DEFAULT_LOCATION = "70 Washington Square S, New York, NY".freeze

  def find_or_create_user(email)
    User.find_by(email: email) || begin
      user = User.new(name: email.split("@").first.titleize, email: email)
      if user.respond_to?(:password=)
        user.password = TEST_PASSWORD
        user.password_confirmation = TEST_PASSWORD
      end
      user.save!
      user
    end
  end

  # Signs in through the sign-in form, the same way a real user would.
  def sign_in_through_ui(email)
    @current_user = find_or_create_user(email)
    if ENV["BDD_SKIP_MISSING_SIGN_IN"] && !Rails.application.routes.url_helpers.respond_to?(:new_user_session_path)
      log "Sign-in isn't built yet (no new_user_session_path); continuing as #{email} without a session."
      return
    end
    visit "/users/sign_in"
    fill_in "Email", with: email
    fill_in "Password", with: TEST_PASSWORD
    click_button "Log in"
  end

  def current_user_record
    @current_user || raise("No user is signed in. Use 'Given I am signed in as ...' first.")
  end

  def event_titled(title)
    Event.find_by!(title: title)
  end

  # Creates an upcoming event hosted by +host+. Pass +skip_validation+ for
  # events in the past, which the model would otherwise reject. Any other
  # keyword, such as online: true, is set as an attribute.
  def create_hosted_event(host, title:, visibility: "public",
                          starts_at: 3.days.from_now, ends_at: nil,
                          location: DEFAULT_LOCATION, skip_validation: false,
                          **attributes)
    event = Event.new(title: title, user_id: host.id, starts_at: starts_at,
                      location: location, visibility: visibility, **attributes)
    # ends_at is added by the event management feature; skip it until it exists
    # so features that only need an event can reach their own steps.
    event.ends_at = ends_at || starts_at + 2.hours if event.respond_to?(:ends_at=)
    skip_validation ? event.save!(validate: false) : event.save!
    remember_event_snapshot(event)
    event
  end

  def remember_event_snapshot(event)
    @event_snapshots ||= {}
    @event_snapshots[event.title] = event.reload.attributes.except("updated_at")
  end

  def event_snapshot(title)
    @event_snapshots&.fetch(title) do
      raise "No snapshot for #{title.inspect}; it was not created in a Given step."
    end
  end

  def datetime_field_value(time)
    time.strftime("%Y-%m-%dT%H:%M")
  end

  def fill_in_valid_event_form(title, allow_scaffold: false)
    fill_in "Title", with: title
    fill_in "Starts at", with: datetime_field_value(3.days.from_now)
    fill_in "Location", with: DEFAULT_LOCATION
    if allow_scaffold && page.has_field?("Visibility", type: "number", wait: 0)
      fill_in "Visibility", with: 0
      fill_in "User", with: current_user_record.id
    else
      select "Public", from: "Visibility"
    end
    if allow_scaffold && page.has_field?("Ends at", wait: 0)
      fill_in "Ends at", with: datetime_field_value(3.days.from_now + 2.hours)
    end
  end
end

World(EventHelpers)

Before("@event_management") do
  @event_count_at_start = Event.count
end
