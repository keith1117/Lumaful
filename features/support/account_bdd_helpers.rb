# Shared fixture and UI contracts for account and check-in specifications.
# Fixtures use today's scaffold columns. When Devise is added, the same fixtures
# receive real passwords; authentication is always performed through the UI.
module AccountBddHelpers
  BDD_PASSWORD = "CampusPass123!".freeze
  # Matches the EventRsvp enum in the RSVP feature (going/maybe/not_going).
  RSVP_STATUSES = { "Going" => 0, "Maybe" => 1, "Can't Go" => 2 }.freeze

  def bdd_user(email, name: "Test User")
    User.find_by!(email: email)
  rescue ActiveRecord::RecordNotFound
    user = User.new(name: name, email: email)
    if user.respond_to?(:password=)
      user.password = BDD_PASSWORD
      user.password_confirmation = BDD_PASSWORD
    end
    user.save!
    user
  end

  def bdd_event(title)
    Event.find_by!(title: title)
  end

  def bdd_create_event(title, host_email: "host@sample.test", visibility: 0, community: nil)
    Event.create!(title: title, user: bdd_user(host_email, name: "Event Host"),
      starts_at: 1.hour.from_now, location: "Campus Center", visibility: visibility, community: community)
  end

  def bdd_sign_in(email, password = BDD_PASSWORD)
    visit "/users/sign_in"
    fill_in "Email", with: email
    fill_in "Password", with: password
    click_button "Log in"
  end

  def bdd_fill_registration(values)
    values.each { |label, value| fill_in label, with: value }
  end

  def bdd_registration_values
    { "Name" => "Casey Doe", "Email" => "casey@campus.test",
      "Password" => BDD_PASSWORD, "Password confirmation" => BDD_PASSWORD }
  end

  def bdd_check_in_path(title)
    "/events/#{bdd_event(title).id}/check_ins"
  end

  def bdd_rsvp(title, email)
    bdd_event(title).event_rsvps.find_by!(user: User.find_by!(email: email))
  end

  def bdd_attendee_row(email)
    find("tr", text: email, exact_text: false)
  end
end

World(AccountBddHelpers)
