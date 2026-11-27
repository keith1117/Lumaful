module CommunitySavedEvents
  def saved_list_path
    bdd_path(:saved_events_path, "/saved_events")
  end

  def open_saved_list
    bdd_page(saved_list_path)
  end

  def saved_entries
    bdd_model("SavedEvent")
  end

  def save_fixture(title, owner: @bdd_member)
    event = lumaful_bdd_event(title)
    @saved_entry = saved_entries.find_or_create_by!(user: owner, event: event)
    event
  end

  def saved_event_row(title)
    find("[data-saved-event]", text: title)
  end

  def save_from_event_page(title)
    bdd_page(event_path(Event.find_by!(title: title)))
    click_on "Save event"
  end

  def send_save_request(title)
    event = Event.find_by!(title: title)
    bdd_request(:post, bdd_path(:event_saved_event_path, "/events/#{event.id}/saved_event", event))
  end

  def saved_details(title, time, location)
    within(saved_event_row(title)) do
      expect(page).to have_link(title, href: event_path(Event.find_by!(title: title)), exact: true)
      expect(page).to have_text(time)
      expect(page).to have_text(location)
    end
  end

  def test_community
    bdd_community("Example University Film Club")
  end

  def film_event
    bdd_restrict(lumaful_bdd_event("Film Club Screening"), test_community)
  end

  def fixture_community_access
    bdd_verify(@bdd_member)
    bdd_member_of(@bdd_member, test_community)
  end

  def occupied_spots(event)
    rsvps = event.event_rsvps.where(status: bdd_rsvp_status("Going"))
    rsvps = rsvps.where(admission_state: "confirmed") if EventRsvp.column_names.include?("admission_state")
    rsvps.count
  end

  def saved_open_spots(event)
    event.reload.capacity - occupied_spots(event)
  end
end

World(CommunitySavedEvents)

Given("I cannot view the school community event {string}") do |title|
  bdd_restrict(lumaful_bdd_event(title), test_community)
end

Given("I have saved the public event {string}") do |title|
  save_fixture(title)
end

Given("{string} has saved the public event {string}") do |member, title|
  save_fixture(title, owner: bdd_account(member))
end

Given("my RSVP for the public event {string} is {string}") do |title, status|
  admission = "confirmed" if status == "Going"
  rsvp = seed_lumaful_rsvp(@bdd_member, lumaful_bdd_event(title), status, admission_state: admission)
  @rsvp_before_save = rsvp.attributes.slice("id", "status", "admission_state")
end

Given("{string} has {int} open spots") do |title, count|
  event = lumaful_bdd_event(title)
  bdd_update(event, capacity: count + occupied_spots(event))
end

Given(/^my Saved Events list (includes|does not include) "([^"]+)"$/) do |state, title|
  if state == "includes"
    save_fixture(title)
  else
    expect(saved_entries.exists?(user: @bdd_member, event: lumaful_bdd_event(title))).to be(false)
  end
end

Given("I have no RSVP for the public event {string}") do |title|
  expect(EventRsvp.exists?(user: @bdd_member, event: lumaful_bdd_event(title))).to be(false)
end

Given("{string} starts on {string} at {string}") do |title, time, location|
  bdd_update(lumaful_bdd_event(title), starts_at: bdd_time(time), location: location)
end

Given("only {string} has saved the public event {string}") do |name, title|
  owner = bdd_account(name)
  event = save_fixture(title, owner: owner)
  expect(saved_entries.where(event: event).pluck(:user_id)).to eq([ owner.id ])
end

Given("I have no saved events") do
  expect(saved_entries.where(user: @bdd_member)).to be_empty
end

Given("I have only saves for events I cannot view") do
  film_event
  save_fixture("Film Club Screening")
end

Given("I have saved the school community event {string} as a member of its community") do |title|
  fixture_community_access
  bdd_restrict(lumaful_bdd_event(title), test_community)
  save_fixture(title)
end

Given("I am no longer a member of the community for that save") do
  remove_membership_fixture(@bdd_member, test_community)
end

Given("I have saved the public events {string} and {string}") do |first, second|
  save_fixture(first)
  save_fixture(second)
end

Given("my only visible saved event is {string}") do |title|
  save_fixture(title)
end

Given("its title, start time, and location have been updated by its host") do |table|
  @previous_saved_details = table.hashes.index_by { |row| row.fetch("Detail") }
  event = @saved_entry.event
  bdd_update(event,
    title: @previous_saved_details.fetch("Title").fetch("Current"),
    starts_at: bdd_time(@previous_saved_details.fetch("Starts at").fetch("Current")),
    location: @previous_saved_details.fetch("Location").fetch("Current"))
end

Given("its host canceled it before its scheduled end time") do
  bdd_update(@saved_entry.event, status: :canceled)
end

Given("I saved the public event {string} before its scheduled end") do |title|
  save_fixture(title)
end

Given("its scheduled end was {string}") do |time|
  bdd_update(@saved_entry.event, ends_at: bdd_time(time))
end

Given("its current status is {string}") do |status|
  bdd_update(@saved_entry.event, status: status)
end

Given("the current time is {string} in the event's time zone") do |time|
  travel_to bdd_time(time)
end

Given("the event {string} was permanently deleted by an authorized process") do |title|
  event = Event.find_by!(title: title)
  @deleted_event_path = event_path(event)
  event.destroy!
end

When("I save {string} from its details page") do |title|
  save_from_event_page(title)
end

When(/^I (?:try to save|request to save) "([^"]+)"(?: again)?$/) do |title|
  send_save_request(title)
end

When("I open my Saved Events list") do
  open_saved_list
end

When("I sign in as {string} and open my Saved Events list") do |name|
  sign_in_lumaful_member bdd_account(name)
  open_saved_list
end

When("I follow the saved link for {string}") do |title|
  click_link title, exact: true
end

When("I open the old event details URL") do
  visit @deleted_event_path
end

When("I reload my Saved Events list") do
  refresh
  expect(page.status_code).to eq(200)
end

When("I leave and open my Saved Events list again") do
  bdd_page(events_path)
  open_saved_list
end

When("I leave that community and open my Saved Events list") do
  bdd_request(:delete, "/communities/#{test_community.id}/membership")
  expect(page.status_code).to be_between(200, 399)
  expect(bdd_memberships(@bdd_member).where(community_id: test_community.id)).to be_empty
  open_saved_list
end

When("I join the community again and open my Saved Events list") do
  bdd_request(:post, "/communities/#{test_community.id}/join")
  expect(page.status_code).to be_between(200, 399)
  expect(bdd_memberships(@bdd_member).where(community_id: test_community.id).count).to eq(1)
  open_saved_list
end

When("I remove {string} from my Saved Events list") do |title|
  open_saved_list
  within(saved_event_row(title)) { click_on "Remove" }
end

When("I request to remove UserB's saved entry for {string}") do |title|
  event = Event.find_by!(title: title)
  entry = saved_entries.find_by!(user: bdd_account("UserB"), event: event)
  bdd_request(:delete, bdd_path(:saved_event_path, "/saved_events/#{entry.id}", entry))
end

Then("it should show {string} exactly once") do |title|
  event = Event.find_by!(title: title)
  expect(page).to have_link(title, href: event_path(event), count: 1, exact: true)
end

Then("the request should create no saved entry for {string}") do |title|
  expect(saved_entries.where(event: Event.find_by!(title: title))).to be_empty
end

Then("my save for {string} should be {string}") do |title, state|
  exists = saved_entries.exists?(user: @bdd_member, event: Event.find_by!(title: title))
  expect(exists).to eq({ "saved" => true, "removed" => false }.fetch(state))
end

Then("my original save for {string} should still be the only saved record") do |title|
  records = saved_entries.where(user: @bdd_member, event: Event.find_by!(title: title))
  expect(records.pluck(:id)).to eq([ @saved_entry.id ])
end

Then("my school verification should still be valid") do
  expect(@bdd_member.reload.verified_school_id).to eq(test_community.school_id)
  expect(@bdd_member.school_verified_at).to be_present
end

Then("my RSVP for {string} should still be {string}") do |title, status|
  rsvp = EventRsvp.find_by!(user: @bdd_member, event: Event.find_by!(title: title))
  expect(rsvp.status).to eq(bdd_rsvp_status(status))
  expect(rsvp.attributes.slice("id", "status", "admission_state")).to eq(@rsvp_before_save)
end

Then("{string} should still have {int} open spots") do |title, count|
  expect(saved_open_spots(lumaful_bdd_event(title))).to eq(count)
end

Then("I should still have no RSVP for {string}") do |title|
  expect(EventRsvp.exists?(user: @bdd_member, event: lumaful_bdd_event(title))).to be(false)
end

Then("the guest list for {string} should not show {string}") do |title, name|
  bdd_page(event_path(lumaful_bdd_event(title)))
  within("[data-guest-list]") { expect(page).to have_no_text(name) }
end

Then(/^(?:it|the original entry) should show "([^"]+)" with "([^"]+)" and "([^"]+)"$/) do |title, time, location|
  saved_details(title, time, location)
end

Then("it should not show {string}") do |title|
  expect(page).to have_no_text(title)
end

Then("I should see a link to browse events") do
  expect(page).to have_link("Browse events", href: events_path)
end

Then("it should show no title, time, location, or details link for {string}") do |title|
  bdd_expect_hidden(page, Event.find_by!(title: title))
end

Then(/^(?:the list should (?:still )?show|it should show) only "([^"]+)"$/) do |title|
  expect(page).to have_css("[data-saved-event]", count: 1)
  expect(saved_event_row(title)).to have_link(title, exact: true)
end

Then("it should still show {string}") do |title|
  expect(saved_event_row(title)).to have_link(title, exact: true)
end

Then("the response should show no details about UserB's saved entry") do
  bdd_expect_hidden(page, @saved_entry.event)
  expect(page).to have_no_link(href: "#{saved_list_path}/#{@saved_entry.id}")
end

Then("the original entry should show none of the previous details") do
  old = @previous_saved_details
  row = saved_event_row(old.fetch("Title").fetch("Current"))
  old.each_value { |detail| expect(row).to have_no_text(detail.fetch("Previous")) }
end

Then("{string} should have the label {string}") do |title, label|
  @status_row = saved_event_row(title)
  expect(@status_row).to have_text(label)
end

Then("it should not have the label {string}") do |label|
  expect(@status_row).to have_no_text(label)
end

Then("I should see the canceled event page for {string}") do |title|
  expect(page).to have_current_path(event_path(Event.find_by!(title: title)))
  expect(page).to have_text(title)
  expect(page).to have_text("Canceled")
end

Then("it should not link to the old details page for {string}") do |title|
  expect(page).to have_no_text(title)
  expect(page).to have_no_link(href: @deleted_event_path)
end
