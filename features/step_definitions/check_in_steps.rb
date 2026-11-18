Given("{string} owns the event {string}") do |email, title|
  bdd_create_event(title, host_email: email)
end

Given("the event {string} has these Going RSVPs:") do |title, table|
  table.hashes.each do |row|
    bdd_event(title).event_rsvps.create!(
      user: bdd_user(row.fetch("email"), name: row.fetch("name")),
      status: AccountBddHelpers::RSVP_STATUSES.fetch("Going"))
  end
end

Given("I am signed in as the host {string}") do |email|
  bdd_sign_in(email)
  expect(page).to have_content("Signed in successfully.")
end

Given("I am signed in as the attendee {string}") do |email|
  bdd_sign_in(email)
  expect(page).to have_content("Signed in successfully.")
end

When("I open check-in for {string}") do |title|
  visit bdd_check_in_path(title)
end

When("I search the attendee list for {string}") do |query|
  fill_in "Search attendees", with: query
  click_button "Search"
end

Then("the check-in list should contain exactly these emails:") do |table|
  expected = table.hashes.map { |row| row.fetch("email") }
  actual = all("table#attendee-list tbody tr td.attendee-email").map(&:text)
  expect(actual).to match_array(expected)
end

Then("{string} should show RSVP state {string} and check-in status {string}") do |email, state, status|
  within bdd_attendee_row(email) do
    expect(page).to have_css(".rsvp-state", exact_text: state)
    expect(page).to have_css(".check-in-status", exact_text: status)
  end
end

Then("the displayed checked-in count should be {int}") do |count|
  expect(page).to have_css("#checked-in-count", exact_text: count.to_s)
end

When("I check in {string}") do |email|
  @check_in_requested_at = Time.current
  within bdd_attendee_row(email) { click_button "Check in" }
end

Then("{string} should have a recorded arrival time for {string}") do |email, title|
  arrived_at = bdd_rsvp(title, email).reload.checked_in_at
  expect(arrived_at).to be_present
  expect(arrived_at).to be_between(@check_in_requested_at - 1.second, Time.current + 1.second)
end

Then("I should remain on check-in for {string}") do |title|
  expect(page).to have_current_path(bdd_check_in_path(title), ignore_query: true)
end

Then("the event {string} should have {int} checked-in attendees") do |title, count|
  expect(bdd_event(title).event_rsvps.where.not(checked_in_at: nil).count).to eq(count)
end

Given("{string} has RSVP eligibility {string} for {string}") do |email, state, title|
  rsvp = bdd_rsvp(title, email)
  case state
  when "waitlisted", "pending approval"
    rsvp.update!(admission_state: state == "waitlisted" ? "waitlisted" : "pending")
  else
    rsvp.update!(status: AccountBddHelpers::RSVP_STATUSES.fetch(state))
  end
end

# A crafted POST uses the same RackTest browser/session as Capybara. It proves
# server-side permissions rather than only checking whether a button is hidden.
When("I submit a check-in request for {string} to {string}") do |email, title|
  page.driver.submit :post, bdd_check_in_path(title), { event_rsvp_id: bdd_rsvp(title, email).id }
end

When("I submit the RSVP for {string} from {string} to check-in for {string}") do |email, source, target|
  page.driver.submit :post, bdd_check_in_path(target), { event_rsvp_id: bdd_rsvp(source, email).id }
end

When("I remember the arrival time of {string} at {string}") do |email, title|
  @original_arrival = bdd_rsvp(title, email).reload.checked_in_at
  expect(@original_arrival).to be_present
end

Then("the arrival time of {string} at {string} should be unchanged") do |email, title|
  expect(bdd_rsvp(title, email).reload.checked_in_at).to eq(@original_arrival)
end

Given("saving check-in for {string} at {string} will fail") do |email, title|
  target_id = bdd_rsvp(title, email).id
  @check_in_failure_callback = proc do |record|
    if record.id == target_id && record.will_save_change_to_checked_in_at?
      record.errors.add(:base, "Check-in storage unavailable")
      throw :abort
    end
  end
  EventRsvp.set_callback(:save, :before, @check_in_failure_callback)
end

After("@check_in") do
  if @check_in_failure_callback
    EventRsvp.skip_callback(:save, :before, @check_in_failure_callback)
  end
end

Then("the response should not expose the attendee list") do
  expect(page).not_to have_css("table#attendee-list")
  expect(page).not_to have_content("alex.two@campus.test")
  expect(page).not_to have_content("sam@campus.test")
end

Given("{string} is attending {string}") do |email, title|
  bdd_event(title).event_rsvps.create!(user: bdd_user(email),
    status: AccountBddHelpers::RSVP_STATUSES.fetch("Going"))
end

When("the host {string} submits two simultaneous check-ins for {string} to {string}") do |host, email, title|
  path = bdd_check_in_path(title)
  rsvp_id = bdd_rsvp(title, email).id
  sessions = Array.new(2) do
    browser = Capybara::Session.new(:rack_test, Capybara.app)
    browser.visit "/users/sign_in"
    browser.fill_in "Email", with: host
    browser.fill_in "Password", with: AccountBddHelpers::BDD_PASSWORD
    browser.click_button "Log in"
    expect(browser).to have_content("Signed in successfully.")
    browser
  end
  ready = Queue.new
  start = Queue.new
  workers = sessions.map do |browser|
    Thread.new do
      Rails.application.executor.wrap do
        ready << true
        start.pop
        browser.driver.submit :post, path, { event_rsvp_id: rsvp_id }
        expect(browser.status_code).to eq(200)
      end
    end
  end
  Timeout.timeout(15) do
    2.times { ready.pop }
    2.times { start << true }
    workers.each(&:value)
  end
ensure
  workers&.each { |worker| worker.kill if worker.alive? }
  workers&.each(&:join)
  sessions&.each(&:reset!)
end
