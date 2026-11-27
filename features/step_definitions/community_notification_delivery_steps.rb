module CommunityDeliverySteps
  def give_sms_number(account)
    bdd_update(account, phone_number: CommunityNotifications::PHONE)
  end

  def delivery_user
    bdd_account("UserA")
  end

  def seed_sms_update(account, status:)
    give_sms_number(account)
    seed_attending(account)
    seed_notice_settings(account, channels: %w[ email sms ])
    @shown_notification = seed_notification(account: account, event: @notice_event, kind: CommunityNotifications::UPDATE,
      body: "Campus Game Night moved to Room 310.")
    seed_delivery(@shown_notification, "email", "sent")
    @shown_sms = seed_delivery(@shown_notification, "sms", status, sid: CommunityTestTwilio::FIRST_SID)
  end

  def pending_sms(account, sid:)
    give_sms_number(account)
    notification = seed_notification(account: account, event: notice_event, kind: CommunityNotifications::UPDATE,
      body: "Campus Game Night moved to Room 310.")
    seed_delivery(notification, "sms", "sent", sid: sid)
  end

  def open_sms_status
    for_notice_account(@shown_notification.user) do
      open_notification(@shown_notification)
      yield find("[data-delivery-channel='sms']")
    end
  end
end

World(CommunityDeliverySteps)

Given("I am signed in as {string} with SMS on and a valid phone number") do |name|
  sign_in_lumaful_member give_sms_number(bdd_account(name))
  seed_notice_settings(@bdd_member, channels: [ "sms" ])
end

Given("a registration confirmation for {string} is waiting to be sent to me") do |title|
  seed_attending(@bdd_member, title)
  event = @notice_event
  confirmation = seed_notification(account: @bdd_member, event: event,
    kind: CommunityNotifications::CONFIRMATION, body: "Your RSVP for #{title} is confirmed.")
  @shown_sms = seed_delivery(confirmation, "sms", "queued")
end

Given("the simulated Twilio service will accept it and return a message ID") do
  @test_twilio.next_sid = CommunityTestTwilio::FIRST_SID
  @test_twilio.next_status = "sent"
end

Given("I am signed in as {string} and use email at {string}") do |name, address|
  sign_in_lumaful_member bdd_account(name, email: address)
  seed_notice_settings(@bdd_member, channels: [ "email" ])
end

Given("I qualify for an update for {string}") do |title|
  seed_attending(@bdd_member, title)
end

Given("I am signed in as {string} and use email and SMS") do |name|
  sign_in_lumaful_member give_sms_number(bdd_account(name))
  seed_notice_settings(@bdd_member, channels: %w[ email sms ])
end

Given("my email update for {string} was sent") do |title|
  expect(title).to eq(CommunityNotifications::GAME)
  seed_sms_update(@bdd_member, status: "queued")
end

Given("{string} and {string} each have an SMS delivery waiting for a result") do |first, second|
  @shown_sms = pending_sms(bdd_account(first), sid: CommunityTestTwilio::FIRST_SID)
  @shown_notification = @shown_sms.notification
  @other_sms = pending_sms(bdd_account(second), sid: CommunityTestTwilio::OTHER_SID)
  @other_sms_before = @other_sms.attributes
end

Given("{string} also has a successful email delivery for the same notification") do |name|
  expect(@shown_notification.user.name).to eq(name)
  @successful_email = seed_delivery(@shown_notification, "email", "sent")
  @email_before = @successful_email.attributes
end

Given("{string} has an SMS delivery waiting for a result") do |name|
  @shown_sms = pending_sms(bdd_account(name), sid: CommunityTestTwilio::FIRST_SID)
  @shown_notification = @shown_sms.notification
  @all_deliveries_before = delivery_snapshot
end

Given("{string} has an SMS marked as delivered") do |name|
  @shown_sms = pending_sms(bdd_account(name), sid: CommunityTestTwilio::FIRST_SID)
  @shown_notification = @shown_sms.notification
  @shown_sms.update!(status: "delivered")
end

Given("{string} still qualifies for email and SMS for {string}") do |name, title|
  account = give_sms_number(bdd_account(name))
  seed_attending(account, title)
  seed_notice_settings(account, channels: %w[ email sms ])
end

Given("UserA's event update was sent by email but failed by SMS") do
  seed_sms_update(delivery_user, status: "failed")
end

Given("the SMS delivery can be tried again") do
  expect(@shown_sms.status).to eq("failed")
  @shown_sms.update!(retryable: true) if @shown_sms.has_attribute?(:retryable)
end

Given("the simulated provider will accept the retry and return a new message ID") do
  @test_twilio.next_sid = CommunityTestTwilio::RETRY_SID
  @test_twilio.next_status = "sent"
end

Given("{string} has an event update with a failed SMS delivery that can be tried again") do |name|
  seed_sms_update(bdd_account(name), status: "failed")
  @shown_sms.update!(retryable: true) if @shown_sms.has_attribute?(:retryable)
end

Given("{string} has an event update with an uncertain SMS result") do |name|
  seed_sms_update(bdd_account(name), status: "unknown")
end

Given("the simulated provider can confirm the original SMS was sent") do
  @test_twilio.lookup_status = "sent"
end

Given(/^before the retry UserA (withdraws their RSVP|turns SMS off)$/) do |change|
  account = delivery_user
  if change == "withdraws their RSVP"
    remove_notice_rsvp_fixture(account, @notice_event)
  else
    notification_preferences(account).update!(channels: [ "email" ])
  end
end

When("the app runs the SMS delivery job") do
  enqueue_delivery(@shown_sms)
  bdd_queue_now
end

When("the app receives a verified delivery confirmation for that message ID") do
  provider_callback(@shown_sms.provider_id, "delivered")
  expect(page.status_code).to be_between(200, 299)
end

When("the app sends the event update by email") do
  host_saves(@notice_event, location: "Room 310")
  bdd_queue_now
end

When(/^the simulated SMS provider (rejects the message|reports delivery failed) for the same update$/) do |result|
  @test_twilio.next_status = result == "rejects the message" ? "failed" : "sent"
  enqueue_delivery(@shown_sms)
  bdd_queue_now
  if result == "reports delivery failed"
    provider_callback(@shown_sms.reload.provider_id, "failed")
    expect(page.status_code).to be_between(200, 299)
  end
end

When("the simulated Twilio service sends a verified delivery confirmation for UserA's SMS") do
  provider_callback(@shown_sms.provider_id, "delivered")
  expect(page.status_code).to be_between(200, 299)
end

When("the app receives a simulated Twilio callback with {string}") do |problem|
  if problem == "invalid authentication"
    provider_callback(@shown_sms.provider_id, "failed", valid: false)
  else
    provider_callback(CommunityTestTwilio::OTHER_SID, "failed")
  end
end

When("the app receives a verified callback for it with {string}") do |status|
  provider_callback(@shown_sms.provider_id, status)
  expect(page.status_code).to be_between(200, 299)
end

When(/^the app (?:retries the SMS through the simulated provider|processes the retry|processes the possible retry)$/) do
  enqueue_delivery(@shown_sms)
  bdd_queue_now
end

Then("the simulated service should receive one message for my phone number") do
  expect(@test_twilio.sent.size).to eq(1)
  expect(@test_twilio.sent.first.fetch(:to)).to eq(@bdd_member.phone_number)
  expect(@test_twilio.sent.first.fetch(:body)).to include(@notice_event.title)
end

Then("the SMS delivery should keep the returned message ID") do
  @shown_notification = notices(event: @notice_event, kind: CommunityNotifications::CONFIRMATION).sole
  @shown_sms = notice_delivery(@shown_notification, "sms")
  expect(@shown_sms.provider_id).to eq(CommunityTestTwilio::FIRST_SID)
end

Then("my notification should show the SMS as submitted or sent") do
  expect(%w[ submitted sent ]).to include(@shown_sms.reload.status)
  open_sms_status { |view| expect(view).to have_text(/submitted|sent/i) }
end

Then("my notification should show the SMS as delivered") do
  expect_notice_status(@shown_notification, "sms", "Delivered")
  open_sms_status { |view| expect(view).to have_text("Delivered") }
end

Then("the test mailbox should have exactly one message for {string} about that update") do |address|
  emails = notice_mail(@bdd_member, @notice_event, CommunityNotifications::UPDATE)
  expect(emails.size).to eq(1)
  @shown_mail = emails.sole
  expect(@shown_mail.to).to eq([ address ])
end

Then("the email should show the same event and message information as my history entry") do
  @shown_notification = notices(event: @notice_event, kind: CommunityNotifications::UPDATE).sole
  expect(notice_mail_body(@shown_mail)).to include(@notice_event.title, @shown_notification.body)
  inspect_notice_content(@shown_notification, @notice_event.title, @shown_notification.body)
end

Then("my history should still contain the update") do
  open_notification_history
  expect(notification_row(@shown_notification)).to have_text(@notice_event.title)
end

Then("its SMS status should show {string}") do |status|
  expect_notice_status(@shown_notification, "sms", status)
  open_sms_status { |view| expect(view).to have_text(status) }
end

Then(/^its email status should still show "([^"]+)"$/) do |status|
  expect_notice_status(@shown_notification, "email", status)
  open_notification(@shown_notification)
  expect(find("[data-delivery-channel='email']")).to have_text(status)
end

Then(/^UserA's SMS status should (?:still )?show "([^"]+)"$/) do |status|
  expect(@shown_sms.reload.status).to eq(status.downcase)
  open_sms_status { |view| expect(view).to have_text(status) }
end

Then("UserB's SMS status and UserA's email status should be unchanged") do
  expect(@other_sms.reload.attributes).to eq(@other_sms_before)
  expect(@successful_email.reload.attributes).to eq(@email_before)
end

Then("UserA's SMS status should be unchanged") do
  expect(@shown_sms.reload.status).to eq(@all_deliveries_before.find { |row| row.first == @shown_sms.id }.fetch(1))
end

Then("no delivery record should be created") do
  expect(delivery_snapshot).to eq(@all_deliveries_before)
end

Then("no new message should be sent") do
  expect(@test_twilio.sent).to be_empty
  expect(ActionMailer::Base.deliveries).to be_empty
end

Then(/^(?:the same notification|that entry) should still have one (?:SMS delivery record|delivery record for SMS)$/) do
  expect(deliveries_for(@shown_notification).where(channel: "sms").pluck(:id)).to eq([ @shown_sms.id ])
end

Then("no new SMS should be sent") do
  expect(@test_twilio.sent).to be_empty
end

Then("the simulated provider should receive one retry for the SMS") do
  expect(@test_twilio.sent.size).to eq(1)
  expect(@test_twilio.sent.first.fetch(:to)).to eq(delivery_user.phone_number)
end

Then("the existing SMS delivery should have the new message ID") do
  expect(@shown_sms.reload.provider_id).to eq(CommunityTestTwilio::RETRY_SID)
end

Then("UserA's history should still have only the original entry for that update") do
  expect(notices(account: delivery_user, event: @notice_event, kind: CommunityNotifications::UPDATE).pluck(:id)).to eq([ @shown_notification.id ])
end

Then("the email status should still show {string}") do |status|
  expect_notice_status(@shown_notification, "email", status)
end

Then("no additional email should be sent") do
  expect(notice_mail(delivery_user, @notice_event, CommunityNotifications::UPDATE)).to be_empty
end

Then("the simulated provider should receive no new SMS for that update") do
  expect(@test_twilio.sent).to be_empty
end

Then("the app should check the original result with the simulated provider") do
  expect(@test_twilio.looked_up).to eq([ CommunityTestTwilio::FIRST_SID ])
end

Then("the existing delivery should show that the SMS was sent") do
  expect(@shown_sms.reload.status).to eq("sent")
  expect(@shown_sms.provider_id).to eq(CommunityTestTwilio::FIRST_SID)
end

Then("the provider should receive no second send request") do
  expect(@test_twilio.sent).to be_empty
end
