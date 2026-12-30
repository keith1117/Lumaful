Given("I am signed in as {string} on the {string} plan") do |name, plan|
  account = bdd_account(name)
  if account.has_attribute?(:plan)
    bdd_update(account, plan: plan.downcase)
  elsif plan == "Premium"
    # Premium comes from a real, current Subscription (subscription management).
    account.update!(plan: Plan.premium)
    Subscription.create!(user: account, status: "active", stripe_subscription_id: "sub_bdd_#{account.id}")
  end
  sign_in_lumaful_member(account)
end

Given("I have no saved notification preferences") do
  expect(notification_preferences).to be_nil
end

Given("I am signed in as {string} with a valid email address and phone number") do |name|
  sign_in_lumaful_member bdd_update(bdd_account(name), phone_number: CommunityNotifications::PHONE)
end

Given("I am signed in as {string} with only notifications in the app enabled") do |name|
  sign_in_lumaful_member bdd_account(name)
  seed_notice_settings(@bdd_member, channels: [ "in_app" ])
end

Given("my settings for {string} have {string}") do |channel, problem|
  case [ channel, problem ]
  when [ "email", "no email address" ]
    @notice_invalid_contact = [ "Email address", "" ]
  when [ "email", "an invalid address" ]
    @notice_invalid_contact = [ "Email address", "invalid-address" ]
  when [ "SMS", "no phone number" ]
    @notice_invalid_contact = [ "Phone number", "" ]
  when [ "SMS", "an invalid number" ]
    @notice_invalid_contact = [ "Phone number", "123" ]
  when [ "SMS", "no consent to send SMS" ]
    @notice_invalid_contact = [ "Phone number", CommunityNotifications::PHONE ]
  else
    raise ArgumentError, "Unexpected delivery setting problem: #{problem}"
  end
  @notice_contact_problem = problem
  @show_sms_consent = problem != "no consent to send SMS"
end

Given("my reminders are on") do
  expect(notification_preferences.reminders_enabled).to be(true)
end

Given("{string} uses only notifications in the app") do |name|
  seed_notice_settings(bdd_account(name), channels: [ "in_app" ])
end

Given("{string} uses only email notifications") do |name|
  seed_notice_settings(bdd_account(name), channels: [ "email" ])
end

Given("I use only email and have a valid phone number") do
  bdd_update(@bdd_member, phone_number: CommunityNotifications::PHONE)
  seed_notice_settings(@bdd_member, channels: [ "email" ])
end

Given("I use email for notifications and have reminders on") do
  seed_notice_settings(@bdd_member, channels: [ "email" ], reminders: true)
end

Given("I use only email and SMS for delivery") do
  bdd_update(@bdd_member, phone_number: CommunityNotifications::PHONE)
  seed_notice_settings(@bdd_member, channels: %w[ email sms ])
end

Given("I use email and notifications in the app") do
  seed_notice_settings(@bdd_member, channels: %w[ email in_app ])
end

Given("I use email for notifications") do
  seed_notice_settings(@bdd_member, channels: [ "email" ])
end

Given("I use notifications in the app") do
  seed_notice_settings(@bdd_member, channels: [ "in_app" ])
end

When("I open my notification preferences") do
  open_notice_settings
end

When("I choose only email and SMS in my notification preferences") do
  choose_notice_channels("email", "sms")
end

When("I give consent to receive SMS") do
  within(notice_settings_form) { check "I agree to receive SMS" }
end

When(/^I turn (?:reminders off|off reminders) and save (?:the settings|my notification preferences)$/) do
  within(notice_settings_form) { uncheck "Event reminders" }
  save_notice_settings
end

When("I reload my notification preferences") do
  open_notice_settings
  refresh
end

When("I try to enable {string} in my notification preferences") do |channel|
  open_notice_settings
  @notice_settings_before_validation = page.text
  choose_notice_channels("in_app", channel.downcase)
  within(notice_settings_form) do
    field, value = @notice_invalid_contact
    fill_in field, with: value
    if channel == "SMS"
      if @show_sms_consent
        check "I agree to receive SMS"
      else
        uncheck "I agree to receive SMS"
      end
    end
  end
  save_notice_settings
end

When("I submit notification preferences with {string}") do |setting|
  fields = { channels: [ "in_app" ], reminders_enabled: true }
  case setting
  when "an unsupported channel"
    fields[:channels] = [ "pager" ]
  when "no selected channels"
    fields[:channels] = []
  when "an invalid reminder setting"
    fields[:reminders_enabled] = "unsupported-setting"
  else
    raise ArgumentError, "Unknown notification setting: #{setting}"
  end
  bdd_request(:patch, "/api/v1/me/notification_preference", { notification_preference: fields }, json: true)
end

When("I submit a notification preference change for {string} through {string}") do |name, entry_point|
  owner = bdd_account(name)
  @notice_preferences_owners = [ @bdd_member, owner ]
  @notice_preferences_before = @notice_preferences_owners.map { |account| notification_preferences(account).attributes }
  fields = { notification_preference: { user_id: owner.id, channels: [ "sms" ], reminders_enabled: false } }
  if entry_point == "the notification preferences form"
    bdd_request(:patch, notice_settings_form[:action], fields)
  else
    bdd_request(:patch, "/api/v1/me/notification_preference", fields, json: true)
  end
end

When("I give consent to receive SMS and switch my delivery channel from email to SMS") do
  choose_notice_channels("sms")
  within(notice_settings_form) { check "I agree to receive SMS" }
end

When("I save my notification preferences") do
  save_notice_settings
end

When("I turn off email and save my notification preferences") do
  within(notice_settings_form) { uncheck "Email" }
  save_notice_settings
end

Then("notifications in the app should be on") do
  expect_channel("in_app", true)
end

Then(/^email and SMS should be (on|off)$/) do |state|
  %w[ email sms ].each { |channel| expect_channel(channel, state == "on") }
end

Then(/^event reminders should (?:still )?be on$/) do
  expect(notice_settings_form).to have_field("Event reminders", type: "checkbox", checked: true)
end

Then("I should see that my notification preferences were saved") do
  expect(page).to have_text(/notification preferences (?:were )?saved/i)
end

Then("notifications in the app and event reminders should be off") do
  expect_channel("in_app", false)
  expect(notice_settings_form).to have_field("Event reminders", type: "checkbox", checked: false)
end

Then("I should see a validation message for {string}") do |channel|
  expected_error =
    if @notice_contact_problem == "no consent to send SMS"
      /consent (?:is required|must be accepted)|(?:must|need to) agree to receive SMS/i
    elsif channel == "SMS"
      /valid phone|phone number .*required|phone number is invalid/i
    else
      /valid email|email address .*required|email address is invalid/i
    end
  expect(@notice_settings_before_validation).not_to match(expected_error)
  expect(page).to have_text(expected_error)
end

Then("notifications in the app should still be my only delivery channel") do
  expect_channel("in_app", true)
  %w[ email sms ].each { |channel| expect_channel(channel, false) }
end

Then("I should see a validation message that explains {string}") do |setting|
  errors = {
    "an unsupported channel" => /unsupported channel|channel is not supported/i,
    "no selected channels" => /choose at least one|select at least one/i,
    "an invalid reminder setting" => /invalid reminder|reminder setting is invalid/i
  }
  expect(page.status_code).to eq(422)
  expect(page.body).to match(errors.fetch(setting))
end

Then("the notification preferences of both accounts should be unchanged") do
  after = @notice_preferences_owners.map { |account| notification_preferences(account).attributes }
  expect(after).to eq(@notice_preferences_before)
end
