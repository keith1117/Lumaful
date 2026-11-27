Given("my notification history contains these messages") do |table|
  @owned_notifications = table.hashes.map do |row|
    message = row.fetch("Message")
    event = lumaful_bdd_event(message.include?("Game Night") ? "Campus Game Night" : "Campus Art Walk")
    kind = message.include?("Confirmed") ? CommunityNotifications::CONFIRMATION : CommunityNotifications::CANCELLATION
    notification = seed_notification(account: @bdd_member, event: event, kind: kind, body: message,
      created_at: bdd_time(row.fetch("Created at")))
    seed_delivery(notification, row.fetch("Channel").downcase, "sent")
    notification
  end
end

Given("{string} has a notification named {string}") do |name, message|
  seed_notification(account: bdd_account(name), event: lumaful_bdd_event("Poetry Reading"),
    kind: CommunityNotifications::UPDATE, body: message)
end

Given("I am signed in as {string} and my notification history is empty") do |name|
  sign_in_lumaful_member bdd_account(name)
  model = "Notification".safe_constantize
  expect(model.exists?(user: @bdd_member)).to be(false) if model&.table_exists?
end

Given("I am signed in as {string} and can view {string}") do |name, title|
  sign_in_lumaful_member bdd_account(name)
  notice_event(title)
end

Given("I have an unread email notification with these details") do |table|
  details = table.rows_hash
  event = notice_event(details.fetch("Event"))
  @shown_notification = seed_notification(account: @bdd_member, event: event,
    kind: details.fetch("Message type").parameterize(separator: "_"),
    body: details.fetch("Message text"), created_at: bdd_time(details.fetch("Time")))
  seed_delivery(@shown_notification, "email", details.fetch("Delivery status").downcase)
end

Given("I have two unread notifications in the app") do
  @shown_notification = seed_notification(account: @bdd_member, event: notice_event,
    kind: CommunityNotifications::CONFIRMATION, body: "Campus Game Night confirmed.")
  @other_notification = seed_notification(account: @bdd_member, event: lumaful_bdd_event("Campus Art Walk"),
    kind: CommunityNotifications::UPDATE, body: "Campus Art Walk moved.")
  [ @shown_notification, @other_notification ].each do |notification|
    seed_delivery(notification, "in_app", "delivered")
  end
end

Given("{string} has an unread notification for {string}") do |name, title|
  @protected_notification = seed_notification(account: bdd_account(name), event: lumaful_bdd_event(title),
    kind: CommunityNotifications::UPDATE, body: "#{title} moved to Room 310.")
end

Given("I received an unread notification for a school community event I could view") do
  event = seed_event_access(@bdd_member)
  @shown_notification = seed_notification(account: @bdd_member, event: event,
    kind: CommunityNotifications::UPDATE, body: "#{event.title} starts in #{event.location}.")
end

When("I open my notification history") do
  open_notification_history
end

When("I open that notification") do
  open_notification(@shown_notification)
end

When(/^I mark (?:one notification|the notification) as read$/) do
  save_notification_as_read(@shown_notification)
end

When("I reload my notification history") do
  open_notification_history
  refresh
end

When("I mark that notification as read again") do
  bdd_request(:patch, "/api/v1/me/notifications/#{@shown_notification.id}", { read: true }, json: true)
  expect(page.status_code).to be_between(200, 299)
end

When("I open notification history in the browser") do
  visit notice_history_path
end

When("I try to {string} through the notifications API") do |action|
  case action
  when "view notification history"
    bdd_request(:get, "/api/v1/me/notifications")
  when "open a notification"
    bdd_request(:get, "/api/v1/me/notifications/#{@protected_notification.id}")
  when "mark a notification as read"
    bdd_request(:patch, "/api/v1/me/notifications/#{@protected_notification.id}", { read: true }, json: true)
  else
    raise ArgumentError, "Unexpected notifications API action: #{action}"
  end
end

When("I request to {string} UserB's notification") do |action|
  if action == "open"
    visit notice_details_path(@protected_notification)
  else
    bdd_request(:patch, "/api/v1/me/notifications/#{@protected_notification.id}", { read: true }, json: true)
  end
end

When("I leave that community") do
  member_leaves_event_community(@bdd_member)
end

When("I open my notification history and the notification") do
  open_notification_history
  @redacted_history = Capybara.string(page.html)
  open_notification(@shown_notification)
end

Then("the page should show {string} before {string}") do |newer, older|
  expect(page).to have_text(newer)
  expect(page).to have_text(older)
  expect(page.text.index(newer)).to be < page.text.index(older)
end

Then("neither of my messages should appear as an alert in the app") do
  @owned_notifications.each do |notification|
    expect(page).to have_no_css("[data-notification-alert='#{notification.id}']")
  end
end

Then("the page should show {string} and the type {string}") do |title, type|
  expect(page).to have_text(title)
  expect(page).to have_text(type)
end

Then("the page should show {string} and {string}") do |body, time|
  expect(page).to have_text(body)
  expect(page).to have_text(time)
end

Then("the delivery status for email should be {string}") do |status|
  open_notification(@shown_notification)
  expect(find("[data-delivery-channel='email']")).to have_text(status)
  expect_notice_status(@shown_notification, "email", status)
end

Then("the notification should be shown as unread") do
  expect_read_marker(@shown_notification, read: false)
end

Then(/^(?:that notification|my notification) should (?:still )?show as read$/) do
  open_notification_history
  expect_read_marker(@shown_notification, read: true)
end

Then(/^my unread indicator should (?:still )?show (\d+)$/) do |count|
  expect(find("[data-notification-unread-count]")).to have_text(count.to_s, exact: true)
end

Then("my other notification should still be unread") do
  expect_read_marker(@other_notification, read: false)
end

Then(/^(?:no notification details|no details from UserB's notification) should be shown$/) do
  expect(page).to have_no_css("[data-notification-id], [data-notification-details]")
  if @protected_notification
    expect(page.body).not_to include(@protected_notification.body)
    expect(page.body).not_to include(@protected_notification.event.title)
  end
end

Then("UserB's notification should still be unread") do
  expect(@protected_notification.reload.read_at).to be_nil
end

Then("both pages should say the event details are unavailable") do
  [ @redacted_history, page ].each do |view|
    expect(view).to have_text(/event details (?:are )?unavailable/i)
  end
end

Then("neither page should show the restricted title, location, message text, or event link") do
  [ @redacted_history, page ].each do |view|
    bdd_expect_hidden(view, @shown_notification.event)
    expect(view).to have_no_text(@shown_notification.body)
  end
end
