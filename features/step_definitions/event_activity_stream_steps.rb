Given("I sign in to view event activity") do
  @dashboard_user = bdd_account("Activity Member")
  visit new_user_session_path
  bdd_submit_sign_in(@dashboard_user)
end

Then("the activity stream sends me to sign in") do
  page.assert_current_path(new_user_session_path)
  page.assert_no_selector("#event-activity-stream")
end

Given("{string} has these recorded entries:") do |title, table|
  event = Event.find_by!(title: title)
  table.hashes.each do |row|
    event.event_posts.create!(
      user: dashboard_member(row.fetch("actor")),
      body: row.fetch("text"),
      activity_kind: row.fetch("kind"),
      created_at: row.fetch("minutes ago").to_i.minutes.ago
    )
  end
end

Given("a private event {string} has a post {string}") do |title, body|
  event = dashboard_event(title, visibility: "private")
  event.event_posts.create!(user: event.user, body: body)
end

Then("the stream lists these entries in order:") do |table|
  within("#event-activity-stream") do
    expected = table.hashes.map { |row| row.values_at("kind", "text") }
    actual = all("[data-activity-entry]").map do |entry|
      [ entry["data-activity-kind"], entry.find("[data-activity-body]").text ]
    end
    assert_equal expected, actual
  end
end

Then("the stream says {string}") do |message|
  within("#event-activity-stream") { page.assert_text(message) }
end

When("I post the comment {string}") do |message|
  fill_in "Comment", with: message
  click_button "Post Comment"
end

When("I post a comment containing only spaces") do
  fill_in "Comment", with: "   "
  click_button "Post Comment"
end

Then("the stream shows my comment {string}") do |message|
  within("#event-activity-stream") do
    within find("[data-activity-entry]", text: message) do
      page.assert_text(@dashboard_user.name)
    end
  end
end

Then("I cannot post a comment") do
  page.assert_no_selector(:field, "Comment")
  page.assert_no_selector(:button, "Post Comment")
end

Then("{string} has no saved comments") do |title|
  assert_empty Event.find_by!(title: title).event_posts
end

Given("{string} has these attendees and SMS preferences:") do |title, table|
  table.hashes.each_with_index do |row, i|
    member = dashboard_member(row.fetch("attendee"))
    valid_phone = format("+1212555%04d", 100 + i)
    if row.fetch("SMS opt-in") == "yes"
      member.update!(phone_number: valid_phone)
      member.create_notification_preference!(channels: [ "sms" ], sms_consent: true)
    end
    # A member's contact information can change after consent was recorded.
    member.update!(phone_number: { "valid" => valid_phone, "invalid" => "123", "missing" => nil }.fetch(row.fetch("phone")))
    rsvp = dashboard_rsvp(title, row.fetch("response"), user: member)
    rsvp.update!(admission_state: row.fetch("admission"))
  end
end

When("I send the text {string}") do |message|
  fill_in "Text message", with: message
  click_button "Send Text Blast"
end

Then("I cannot send a text blast") do
  page.assert_selector("#event-activity-stream")
  page.assert_no_selector(:field, "Text message")
  page.assert_no_selector(:button, "Send Text Blast")
end

Then("exactly these attendees have a queued text {string} for {string}:") do |message, title, table|
  event = Event.find_by!(title: title)
  expected = table.raw.flatten.map { |name| [ event.id, dashboard_member(name).id, message ] }
  actual = ActiveJob::Base.queue_adapter.enqueued_jobs.filter_map do |job|
    job[:args] if job[:job].name == "TextBlastDeliveryJob"
  end
  assert_equal expected.sort, actual.sort
end

Then("no text blast deliveries are queued") do
  jobs = ActiveJob::Base.queue_adapter.enqueued_jobs
  refute jobs.any? { |job| job[:job].name == "TextBlastDeliveryJob" }
end
