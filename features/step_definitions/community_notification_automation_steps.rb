Given("I am signed in as {string} with notifications in the app on") do |name|
  sign_in_lumaful_member bdd_account(name)
  seed_notice_settings(@bdd_member, channels: [ "in_app" ])
end

Given("I am signed in as {string} with email and reminders on") do |name|
  sign_in_lumaful_member bdd_account(name)
  seed_notice_settings(@bdd_member, channels: [ "email" ], reminders: true)
end

Given("I am signed in as {string} with confirmed attendance for {string}") do |name, title|
  sign_in_attending(name, title)
end

Given("I am signed in as {string} with confirmed attendance and reminders on") do |name|
  sign_in_attending(name)
  seed_notice_settings(@bdd_member, channels: [ "in_app" ], reminders: true)
end

Given("I am signed in as {string} with reminders on for {string}") do |name, title|
  notice_event(title)
  sign_in_lumaful_member bdd_account(name)
  seed_notice_settings(@bdd_member, channels: [ "in_app" ], reminders: true)
end

Given("the public event {string} starts on {string} at {string}") do |title, time, location|
  bdd_update(notice_event(title), starts_at: bdd_time(time), location: location)
end

Given("{string} starts on {string} in New York at {string}") do |title, time, location|
  bdd_update(notice_event(title), starts_at: bdd_time(time), location: location)
end

Given("the event can confirm my attendance immediately") do
  bdd_update(@notice_event, approval_required: false) if @notice_event.has_attribute?(:approval_required)
end

Given("my Going RSVP for {string} has {string} admission") do |title, state|
  seed_lumaful_rsvp(@bdd_member, notice_event(title), "Going", admission_state: state)
end

Given("{string} has the only confirmed spot for {string}") do |name, title|
  bdd_update(notice_event(title), capacity: 1)
  seed_attending(bdd_account(name), title)
end

Given("my RSVP has not been confirmed yet") do
  seed_lumaful_rsvp(@bdd_member, @notice_event, "Going", admission_state: "pending")
  schedule_reminder(@notice_event)
end

Given("{string} has confirmed attendance for {string} and uses notifications in the app") do |name, title|
  account = bdd_account(name)
  seed_attending(account, title)
  seed_notice_settings(account, channels: [ "in_app" ])
end

Given("{string} withdrew from {string} before it was canceled") do |name, title|
  account = bdd_account(name)
  remove_notice_rsvp_fixture(account, notice_event(title))
  seed_notice_settings(account, channels: [ "in_app" ])
end

Given(/^(?:an update for "([^"]+)"|an ordinary update for "([^"]+)") is waiting to be sent to me$/) do |public_title, restricted_title|
  event = restricted_title ? seed_event_access(@bdd_member, restricted_title) : notice_event(public_title)
  previous_location = event.location
  event.update_columns(location: "Room 310")
  stage_event_notice(event, CommunityNotifications::UPDATE, @bdd_member,
    changes: { "location" => [ previous_location, event.location ] })
end

Given("a reminder for {string} is waiting to be sent") do |title|
  schedule_reminder(notice_event(title))
end

Given("the host has canceled {string} and its cancellation notice is waiting to be sent") do |title|
  event = notice_event(title)
  event.update_columns(status: "canceled")
  stage_event_notice(event, CommunityNotifications::CANCELLATION, @bdd_member)
end

Given("{string} had confirmed attendance and access when the host canceled {string}") do |name, title|
  account = bdd_account(name)
  seed_event_access(account, title)
  seed_attending(account, title)
  seed_notice_settings(account, channels: [ "in_app" ])
  @notice_event.update_columns(status: "canceled")
  stage_event_notice(@notice_event, CommunityNotifications::CANCELLATION, account)
end

Given("a cancellation notice is waiting to be sent to {string}") do |name|
  account = bdd_account(name)
  expect(@waiting_event_notice.fetch(:recipient_ids)).to eq([ account.id ])
  expect(notice_for(@notice_event.title, CommunityNotifications::CANCELLATION, account: account)).to be_empty
end

Given("{string} no longer has access to {string}") do |name, title|
  expect(@notice_event.title).to eq(title)
  remove_membership_fixture(bdd_account(name), event_community)
end

Given(/^I have (withdrawn my RSVP|left the event community) since the update was queued$/) do |change|
  if change == "withdrawn my RSVP"
    remove_notice_rsvp_fixture(@bdd_member, @notice_event)
  else
    remove_membership_fixture(@bdd_member, event_community)
  end
end

Given("my participation in the upcoming event {string} is {string}") do |title, state|
  event = notice_event(title)
  case state
  when "saved the event with no RSVP"
    bdd_model("SavedEvent").create!(user: @bdd_member, event: event)
    expect(event.event_rsvps.where(user: @bdd_member)).to be_empty
  when "Maybe", "Can't Go"
    seed_lumaful_rsvp(@bdd_member, event, state)
  else
    normalized = { "pending approval" => "pending", "declined by the host" => "declined" }
    seed_lumaful_rsvp(@bdd_member, event, "Going", admission_state: normalized.fetch(state, state))
  end
  schedule_reminder(event)
end

Given("{string} qualifies for a notification for a {string}") do |name, change|
  @noticed_account = bdd_account(name)
  seed_notice_settings(@noticed_account, channels: [ "in_app" ])
  @notification_trigger = change
  notice_event
  seed_attending(@noticed_account) unless change == "confirmed RSVP transition"
end

Given("{string} has confirmed attendance and already received a location update for {string}") do |name, title|
  @noticed_account = bdd_account(name)
  seed_attending(@noticed_account, title)
  seed_notice_settings(@noticed_account, channels: [ "in_app" ])
  @first_notice = seed_notification(account: @noticed_account, event: @notice_event,
    kind: CommunityNotifications::UPDATE, body: "The location changed to #{@notice_event.location}.")
end

Given("a reminder for {string} is due for {string} and has not been sent") do |title, name|
  account = bdd_account(name)
  seed_event_access(account, title)
  seed_attending(account, title)
  seed_notice_settings(account, channels: [ "in_app" ], reminders: true)
  schedule_reminder(@notice_event)
  travel_to(reminder_time(@notice_event))
end

Given("{string} happens before the reminder can be sent") do |change|
  account = bdd_account("UserA")
  case change
  when "UserA withdraws the RSVP"
    remove_notice_rsvp_fixture(account, @notice_event)
  when "UserA loses access to the event"
    remove_membership_fixture(account, event_community)
  when "UserA turns reminders off"
    notification_preferences(account).update!(reminders_enabled: false)
  when "the host cancels the event"
    @notice_event.update_columns(status: "canceled")
  when "the event starts"
    travel_to(@notice_event.starts_at)
  else
    raise ArgumentError, "Unrecognized reminder change: #{change}"
  end
end

Given("{string} has confirmed attendance and reminders on for {string}") do |name, title|
  account = bdd_account(name)
  seed_attending(account, title)
  seed_notice_settings(account, channels: [ "in_app" ], reminders: true)
end

Given("the event has a queued reminder for its original start time") do
  @old_reminder_time = reminder_time(@notice_event)
  schedule_reminder(@notice_event)
end

Given("{string} received the current reminder for {string} by email and SMS") do |name, title|
  account = bdd_update(bdd_account(name), phone_number: CommunityNotifications::PHONE)
  seed_attending(account, title)
  seed_notice_settings(account, channels: %w[ email sms ])
  travel_to(reminder_time(@notice_event))
  @original_reminder = seed_notification(account: account, event: @notice_event,
    kind: CommunityNotifications::REMINDER, body: "#{title} starts at #{@notice_event.starts_at}.")
  seed_delivery(@original_reminder, "email", "sent")
  seed_delivery(@original_reminder, "sms", "sent", sid: CommunityTestTwilio::FIRST_SID)
  @reminder_sends = [ ActionMailer::Base.deliveries.size, @test_twilio.sent.size ]
end

Given("{string} has not started") do |title|
  expect(Event.find_by!(title: title).starts_at).to be > Time.current
end

When("I choose {string} for {string}") do |choice, title|
  bdd_page(event_path(notice_event(title)))
  click_on choice
end

When(/^the app (?:sends the new notifications|sends the registration confirmation|processes notifications for my RSVP in that state|sends the event update|checks for event updates|processes the waiting notifications)$/) do
  run_due_notification_jobs
end

When(/^the app (?:processes the waiting update|sends the cancellation notice|processes the waiting cancellation notice)$/) do
  run_waiting_event_notice
end

When("the app processes the due reminder") do
  travel_to([ Time.current, reminder_time(@notice_event) ].max)
  run_due_notification_jobs
end

When(/^the host (?:changes the location of|saves a location change for) "([^"]+)"$/) do |title|
  host_saves(notice_event(title), location: "Room 310")
end

When("my RSVP for {string} becomes confirmed") do |title|
  confirm_notice_rsvp(notice_event(title))
end

When("the event host approves my pending RSVP") do
  approve_pending_notice_rsvp(@notice_event)
end

When("{string} gives up their confirmed spot for {string}") do |name, title|
  change_notice_rsvp(lumaful_bdd_event(title), "Can't Go", account: bdd_account(name))
end

When("the host saves {string} as the event's {string}") do |value, detail|
  attributes = { "title" => :title, "start time" => :starts_at, "location" => :location }
  attribute = attributes.fetch(detail)
  saved_value = detail == "start time" ? bdd_time(value) : value
  host_saves(@notice_event, attribute => saved_value)
  expect(@notice_event.public_send(attribute)).to eq(saved_value)
end

When("the host cancels {string} and the event no longer accepts attendance") do |title|
  event = notice_event(title)
  cancel_notice_event(event)
  for_notice_account(bdd_account("UserA")) do
    bdd_page(event_path(event))
    expect(page).to have_no_button("Going")
  end
end

When(/^the app processes (?:the cancellation notices and the due reminder|event updates and reminders at their due times)$/) do
  travel_to(reminder_time(@notice_event))
  run_due_notification_jobs
end

When("the app processes the notification for that change") do
  @change_jobs = remember_pending_jobs do
    case @notification_trigger
    when "confirmed RSVP transition"
      @notification_kind = CommunityNotifications::CONFIRMATION
      confirm_notice_rsvp(@notice_event, account: @noticed_account)
    when "saved event update"
      @notification_kind = CommunityNotifications::UPDATE
      host_saves(@notice_event, location: "Room 310")
    when "event cancellation"
      @notification_kind = CommunityNotifications::CANCELLATION
      cancel_notice_event(@notice_event)
    end
  end
  bdd_queue_now
end

When("the app replays the notification work for that change") do
  @change_jobs.each { |job| ActiveJob::Base.execute(job) }
  bdd_queue_now
end

When("the host saves {string} again with the same details") do |title|
  host_saves(notice_event(title))
end

When("the host saves a different location and the app sends the update") do
  host_saves(@notice_event, location: "Room 410")
  bdd_queue_now
end

When("the reminder job runs a minute before the reminder is due") do
  run_reminder_at(@notice_event, reminder_time(@notice_event) - 1.minute)
end

When("the reminder job runs at {string} in New York") do |time|
  run_reminder_at(@notice_event, bdd_time(time))
end

When("my RSVP is confirmed exactly when the reminder is due and before it is sent") do
  travel_to(reminder_time(@notice_event))
  approve_pending_notice_rsvp(@notice_event)
end

When("my RSVP is confirmed one minute after the reminder was due") do
  travel_to(reminder_time(@notice_event) + 1.minute)
  approve_pending_notice_rsvp(@notice_event)
end

When("the app processes the queued reminder") do
  run_due_notification_jobs
end

When("the host moves the start time two days later") do
  host_saves(@notice_event, starts_at: @notice_event.starts_at + 2.days)
end

When("the app runs the old job when the old reminder was due") do
  travel_to(@old_reminder_time)
  run_due_notification_jobs
end

When("the app processes reminders 24 hours before the new start time") do
  travel_to(reminder_time(@notice_event))
  bdd_queue_now
end

When("the host moves the start to 12 hours from now") do
  host_saves(@notice_event, starts_at: 12.hours.from_now)
end

When("the app processes the event update and any reminder jobs") do
  run_due_notification_jobs
end

When("the app runs the job for that same reminder again") do
  run_reminder_at(@notice_event, Time.current)
end

Then("I should get the event update by SMS") do
  expect_received(@notice_event.title, CommunityNotifications::UPDATE, "sms")
end

Then("no email about that update should be sent to me") do
  expect(notice_mail(@bdd_member, @notice_event, CommunityNotifications::UPDATE)).to be_empty
end

Then("I should get no reminder for {string}") do |title|
  expect_no_notification(title, CommunityNotifications::REMINDER)
end

Then("I should get a location update for {string} by email") do |title|
  expect_received(title, CommunityNotifications::UPDATE, "email")
  expect(@shown_notification.body).to include(@shown_notification.event.location)
end

Then("I should get a registration confirmation for {string} by email") do |title|
  expect_received(title, CommunityNotifications::CONFIRMATION, "email")
end

Then("I should get exactly one registration confirmation in the app for {string}") do |title|
  expect_received(title, CommunityNotifications::CONFIRMATION, "in_app")
end

Then("my Going RSVP for {string} should have {string} admission") do |title, state|
  rsvp = EventRsvp.find_by!(user: @bdd_member, event: Event.find_by!(title: title))
  expect(rsvp.status).to eq(bdd_rsvp_status("Going"))
  expect(rsvp.admission_state).to eq(state)
end

Then(/^my (?:notification )?history should have exactly one confirmation for "([^"]+)"$/) do |title|
  expect(notice_for(title, CommunityNotifications::CONFIRMATION).count).to eq(1)
  @shown_notification = notice_for(title, CommunityNotifications::CONFIRMATION).sole
  open_notification_history
  expect(page).to have_css("[data-notification-id='#{@shown_notification.id}']", count: 1)
end

Then("the message should show {string} and {string}") do |time, location|
  inspect_notice_content(@shown_notification, time, location)
  expect(@shown_notification.body).to include(@shown_notification.event.title, time, location)
end

Then("I should have an unread alert in the app for the confirmation") do
  open_notification_history
  expect(notification_row(@shown_notification)).to have_css("[data-notification-unread]")
  expect(page).to have_css("[data-notification-alert='#{@shown_notification.id}']", count: 1)
end

Then("my history should still have no registration confirmation for {string}") do |title|
  expect_no_notification(title, CommunityNotifications::CONFIRMATION)
end

Then("I should see an update for the event in my notification history") do
  expect_received(@notice_event.reload.title, CommunityNotifications::UPDATE, "in_app")
end

Then("the update should identify the event and show the new {string} as {string}") do |detail, value|
  inspect_notice_content(@shown_notification, @notice_event.reload.title, value)
  expect(@shown_notification.body).to include(value), "Expected the notification body to show #{value} as the new #{detail}."
end

Then("{string} should have exactly one notification saying {string} was canceled") do |name, title|
  result = notice_for(title, CommunityNotifications::CANCELLATION, account: bdd_account(name))
  expect(result.count).to eq(1)
  expect(result.sole.body).to include(title).and match(/cancel/i)
end

Then("{string} should have no cancellation notice for {string}") do |name, title|
  expect_no_notification(title, CommunityNotifications::CANCELLATION, account: bdd_account(name))
end

Then("neither member should get an event reminder for {string}") do |title|
  %w[ UserA UserB ].each do |name|
    expect_no_notification(title, CommunityNotifications::REMINDER, account: bdd_account(name))
  end
end

Then("I should see the cancellation notice in the app") do
  expect_received(@notice_event.title, CommunityNotifications::CANCELLATION, "in_app")
  inspect_notice_content(@shown_notification, @notice_event.title, "canceled")
end

Then("no email about the cancellation should be sent to me") do
  expect(notice_mail(@bdd_member, @notice_event, CommunityNotifications::CANCELLATION)).to be_empty
end

Then("no cancellation notice for {string} should be sent to {string}") do |title, name|
  expect_no_notification(title, CommunityNotifications::CANCELLATION, account: bdd_account(name))
end

Then("I should get no event update for {string}") do |title|
  expect_no_notification(title, CommunityNotifications::UPDATE)
end

Then("{string} should have exactly one history entry for that change") do |name|
  entries = notices(account: bdd_account(name), event: @notice_event, kind: @notification_kind)
  expect(entries.count).to eq(1)
  @original_change_notice_id = entries.sole.id
end

Then("{string} should still have only the original entry for that change") do |name|
  entries = notices(account: bdd_account(name), event: @notice_event, kind: @notification_kind)
  expect(entries.pluck(:id)).to eq([ @original_change_notice_id ])
end

Then("{string} should still have only the original update") do |name|
  expect(notices(account: bdd_account(name), event: @notice_event, kind: CommunityNotifications::UPDATE).pluck(:id)).to eq([ @first_notice.id ])
end

Then("{string} should have a separate notice for the new location") do |name|
  updates = notices(account: bdd_account(name), event: @notice_event, kind: CommunityNotifications::UPDATE)
  expect(updates.count).to eq(2)
  expect(updates.where.not(id: @first_notice.id).sole.body).to include(@notice_event.reload.location)
end

Then("I should get a reminder for {string} by email and in the app") do |title|
  expect_received(title, CommunityNotifications::REMINDER, "email")
  expect_received(title, CommunityNotifications::REMINDER, "in_app")
end

Then("the reminder should show {string} and {string}") do |time, location|
  inspect_notice_content(@shown_notification, time, location)
  message = notice_mail(@bdd_member, @notice_event, CommunityNotifications::REMINDER).sole
  expect(notice_mail_body(message)).to include(time, location)
end

Then("I should get exactly one email reminder for {string}") do |title|
  expect_received(title, CommunityNotifications::REMINDER, "email")
end

Then("my history should have exactly one reminder for {string}") do |title|
  expect(notice_for(title, CommunityNotifications::REMINDER).count).to eq(1)
end

Then(/^"([^"]+)" should get no reminder for "([^"]+)"(?: at the old time)?$/) do |name, title|
  expect_no_notification(title, CommunityNotifications::REMINDER, account: bdd_account(name))
end

Then("{string} should get exactly one reminder with the new start time") do |name|
  reminders = notices(account: bdd_account(name), event: @notice_event, kind: CommunityNotifications::REMINDER)
  expect(reminders.count).to eq(1)
  expect(reminders.sole.body).to include(@notice_event.reload.starts_at.in_time_zone(CommunityBddContext::ZONE).strftime("%B %-d, %Y at %-I:%M %p"))
end

Then("{string} should get an event update with the new start time") do |name|
  updates = notices(account: bdd_account(name), event: @notice_event, kind: CommunityNotifications::UPDATE)
  expect(updates.count).to eq(1)
  expect(updates.sole.body).to include(@notice_event.reload.starts_at.in_time_zone(CommunityBddContext::ZONE).strftime("%B %-d, %Y at %-I:%M %p"))
end

Then("{string} should still have exactly one reminder in history for {string}") do |name, title|
  expect(notice_for(title, CommunityNotifications::REMINDER, account: bdd_account(name)).pluck(:id)).to eq([ @original_reminder.id ])
end

Then("no additional email or SMS should be sent for that reminder") do
  expect([ ActionMailer::Base.deliveries.size, @test_twilio.sent.size ]).to eq(@reminder_sends)
end
