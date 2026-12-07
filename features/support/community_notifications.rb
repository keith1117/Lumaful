require "openssl"

# The test client keeps all SMS requests and results inside the scenario.
class CommunityTestTwilio
  AUTH_TOKEN = "test-only-twilio-token".freeze
  FIRST_SID = "SM00000000000000000000000000000001".freeze
  RETRY_SID = "SM00000000000000000000000000000002".freeze
  OTHER_SID = "SM00000000000000000000000000000003".freeze

  Message = Struct.new(:sid, :status, keyword_init: true)
  Lookup = Struct.new(:client, :sid) do
    def fetch
      client.fetch(sid)
    end
  end

  attr_reader :sent, :looked_up
  attr_accessor :next_sid, :next_status, :lookup_status

  def initialize
    @sent = []
    @looked_up = []
    @next_sid = FIRST_SID
    @next_status = "sent"
    @lookup_status = "sent"
  end

  def messages(sid = nil)
    sid ? Lookup.new(self, sid) : self
  end

  def create(**fields)
    @sent << fields
    Message.new(sid: next_sid, status: next_status)
  end

  def fetch(sid)
    @looked_up << sid
    Message.new(sid: sid, status: lookup_status)
  end

  def signature(url, params)
    data = params.sort.reduce(url) { |value, (key, field)| value + key + field }
    OpenSSL::HMAC.base64digest("SHA1", AUTH_TOKEN, data)
  end
end

module CommunityNotifications
  GAME = "Campus Game Night".freeze
  FILM = "Film Club Screening".freeze
  PHONE = "+12125550101".freeze
  CONFIRMATION = "registration_confirmation".freeze
  UPDATE = "event_update".freeze
  CANCELLATION = "event_cancellation".freeze
  REMINDER = "reminder".freeze
  CHANNEL_LABELS = { "in_app" => "In app", "email" => "Email", "sms" => "SMS" }.freeze
  MESSAGE_TERMS = {
    CONFIRMATION => /confirm/i, UPDATE => /updat|chang|mov/i,
    CANCELLATION => /cancel/i, REMINDER => /remind/i
  }.freeze

  def notification_preferences(account = @bdd_member)
    bdd_model("NotificationPreference").find_by(user: account)
  end

  def seed_notice_settings(account, channels:, reminders: true, sms_consent: channels.include?("sms"))
    settings = bdd_model("NotificationPreference").find_or_initialize_by(user: account)
    settings.update!(channels: channels, reminders_enabled: reminders, sms_consent: sms_consent)
    settings
  end

  def prefs_page_path
    bdd_path(:edit_notification_preference_path, "/notification_preferences/edit")
  end

  def open_notice_settings
    bdd_page(prefs_page_path)
  end

  def notice_settings_form
    open_notice_settings unless page.current_path == prefs_page_path
    find("form[data-notification-preferences]")
  end

  def choose_notice_channels(*channels)
    within(notice_settings_form) do
      CHANNEL_LABELS.each do |channel, label|
        if channels.include?(channel)
          check label
        else
          uncheck label
        end
      end
    end
  end

  def save_notice_settings
    within(notice_settings_form) { click_on "Save notification preferences" }
  end

  def expect_channel(channel, enabled)
    expect(notice_settings_form).to have_field(CHANNEL_LABELS.fetch(channel), type: "checkbox", checked: enabled)
  end

  def notice_event(title = GAME)
    @notice_event = lumaful_bdd_event(title)
  end

  def seed_attending(account, title = GAME)
    queued = enqueued_jobs.dup
    seed_lumaful_rsvp(account, notice_event(title), "Going", admission_state: "confirmed")
  ensure
    enqueued_jobs.replace(queued)
  end

  def sign_in_attending(name, title = GAME)
    account = sign_in_lumaful_member(bdd_account(name))
    seed_attending(account, title)
    account
  end

  def event_community
    bdd_community("Example University Film Club")
  end

  def seed_event_access(account, title = FILM)
    community = event_community
    bdd_restrict(notice_event(title), community)
    bdd_verify(account)
    bdd_member_of(account, community)
    @notice_event
  end

  def for_notice_account(account)
    previous_account = @bdd_member
    return yield if previous_account == account

    sign_in_lumaful_member(account)
    yield
  ensure
    if previous_account != account
      previous_account ? sign_in_lumaful_member(previous_account) : bdd_sign_out
    end
  end

  def host_saves(event, **fields)
    for_notice_account(event.user) do
      bdd_request(:patch, event_path(event),
        { event: { title: event.title, starts_at: event.starts_at, location: event.location }.merge(fields) })
      expect(page.status_code).to be_between(200, 399)
    end
    event.reload
  end

  def cancel_notice_event(event)
    for_notice_account(event.user) do
      bdd_request(:patch, cancel_event_path(event), {})
      expect(page.status_code).to be_between(200, 399)
    end
    event.reload
    expect(event.status).to eq("canceled"), "Expected the event to stay in storage with Canceled status."
  end

  def change_notice_rsvp(event, status, account: @bdd_member)
    response = bdd_rsvp_status(status)
    for_notice_account(account) do
      bdd_request(:put, "/api/v1/events/#{event.id}/rsvp", { status: response }, json: true)
      expect(page.status_code).to be_between(200, 299)
    end
    rsvp = EventRsvp.find_by!(user: account, event: event)
    expect(rsvp.status).to eq(response)
    rsvp
  end

  def confirm_notice_rsvp(event, account: @bdd_member)
    rsvp = change_notice_rsvp(event, "Going", account: account)
    expect(rsvp.admission_state).to eq("confirmed")
  end

  def approve_pending_notice_rsvp(event)
    rsvp = EventRsvp.find_by!(user: @bdd_member, event: event)
    expect(rsvp.admission_state).to eq("pending")
    for_notice_account(event.user) do
      bdd_request(:patch, "/api/v1/events/#{event.id}/guests/#{rsvp.id}", { admission_state: "confirmed" }, json: true)
      expect(page.status_code).to be_between(200, 299)
    end
    expect(rsvp.reload.admission_state).to eq("confirmed")
  end

  def remove_notice_rsvp_fixture(account, event)
    event.event_rsvps.where(user: account).delete_all
  end

  def notices(account: @bdd_member, event: nil, kind: nil)
    result = bdd_model("Notification").where(user: account)
    result = result.where(event: event) if event
    result = result.where(notification_type: kind) if kind
    result
  end

  def notice_for(title, kind, account: @bdd_member)
    notices(account: account, event: Event.find_by!(title: title), kind: kind)
  end

  def seed_notification(account:, event:, kind:, body:, created_at: Time.current)
    bdd_model("Notification").create!(user: account, event: event, notification_type: kind, body: body, created_at: created_at)
  end

  def seed_delivery(notification, channel, status, sid: nil)
    attributes = { notification_id: notification.id, channel: channel, status: status }
    attributes[:provider_id] = sid if sid
    bdd_model("NotificationDelivery").create!(attributes)
  end

  def deliveries_for(notification)
    bdd_model("NotificationDelivery").where(notification: notification)
  end

  def notice_delivery(notification, channel)
    deliveries_for(notification).find_by!(channel: channel)
  end

  def expect_notice_status(notification, channel, expected)
    expect(notice_delivery(notification, channel).status).to eq(expected.downcase)
  end

  def notice_mail(account, event, kind)
    ActionMailer::Base.deliveries.select do |message|
      Array(message.to).include?(account.email) && message.subject.to_s.match?(MESSAGE_TERMS.fetch(kind)) &&
        (message.subject.include?(event.title) || notice_mail_body(message).include?(event.title))
    end
  end

  def notice_mail_body(message)
    content = message.text_part&.decoded || message.html_part&.decoded || message.decoded
    Nokogiri::HTML.fragment(content).text
  end

  def expect_no_notification(title, kind, account: @bdd_member)
    event = Event.find_by!(title: title)
    expect(notices(account: account, event: event, kind: kind)).to be_empty
    expect(notice_mail(account, event, kind)).to be_empty
    if account.respond_to?(:phone_number) && account.phone_number.present?
      sms = @test_twilio.sent.select { |call| call.fetch(:to) == account.phone_number }
      matching = sms.select do |call|
        text = call.fetch(:body)
        text.include?(event.title) && text.match?(MESSAGE_TERMS.fetch(kind))
      end
      expect(matching).to be_empty
    end
  end

  def expect_received(title, kind, channel, account: @bdd_member)
    event = Event.find_by!(title: title)
    expect(notices(account: account, event: event, kind: kind).count).to eq(1)
    @shown_notification = notices(account: account, event: event, kind: kind).sole
    case channel
    when "email"
      expect(notice_mail(account, event, kind).size).to eq(1)
    when "sms"
      submissions = @test_twilio.sent.select do |call|
        call.fetch(:to) == account.phone_number && call.fetch(:body).include?(event.title)
      end
      expect(submissions.size).to eq(1)
    when "in_app"
      open_notification_history
      expect(notification_row(@shown_notification)).to have_css("[data-notification-unread]")
      expect(page).to have_css("[data-notification-alert='#{@shown_notification.id}']", count: 1)
    end
  end

  def notice_history_path
    bdd_path(:notifications_path, "/notifications")
  end

  def notice_details_path(notification)
    bdd_path(:notification_path, "/notifications/#{notification.id}", notification)
  end

  def open_notification_history
    bdd_page(notice_history_path)
  end

  def open_notification(notification)
    bdd_page(notice_details_path(notification))
  end

  def notification_row(notification)
    find("[data-notification-id='#{notification.id}']")
  end

  def save_notification_as_read(notification)
    open_notification(notification)
    click_on "Mark as read"
  end

  def expect_read_marker(notification, read:)
    notification.reload
    expect(notification.read_at.present?).to eq(read)
    expect(notification_row(notification)).to have_css(read ? "[data-notification-read]" : "[data-notification-unread]")
  end

  def inspect_notice_content(notification, *details)
    open_notification(notification)
    details.each { |detail| expect(page).to have_text(detail) }
  end

  def reminder_time(event)
    event.reload.starts_at - 24.hours
  end

  def notice_job(name)
    job = name.safe_constantize
    expect(job).not_to be_nil, "Lumaful needs #{name} to process this scenario."
    job
  end

  def schedule_reminder(event)
    @scheduled_reminder = { at: reminder_time(event), arguments: [ event.id, event.starts_at.iso8601 ] }
  end

  def run_due_notification_jobs
    if @scheduled_reminder && @scheduled_reminder[:at] <= Time.current
      reminder = @scheduled_reminder
      @scheduled_reminder = nil
      notice_job("EventReminderJob").set(wait_until: reminder[:at]).perform_later(*reminder[:arguments])
    end
    bdd_queue_now
  end

  def stage_event_notice(event, kind, account, changes: {})
    @waiting_event_notice = {
      event_id: event.id, notification_type: kind, recipient_ids: [ account.id ], changes: changes
    }
  end

  def run_waiting_event_notice
    notice_job("EventNotificationJob").perform_later(**@waiting_event_notice)
    run_due_notification_jobs
  end

  def run_reminder_at(event, time)
    travel_to(time)
    notice_job("EventReminderJob").perform_now(event.id, event.reload.starts_at.iso8601)
    bdd_queue_now
  end

  def enqueue_delivery(delivery)
    notice_job("NotificationDeliveryJob").perform_later(delivery.id)
  end

  def remember_pending_jobs
    old = enqueued_jobs.dup
    yield
    jobs = enqueued_jobs - old
    expect(jobs).not_to be_empty, "Expected the app to queue notification work for this change."
    jobs
  end

  def provider_callback(sid, status, valid: true)
    path = bdd_path(:twilio_status_path, "/webhooks/twilio/status")
    params = { "MessageSid" => sid, "MessageStatus" => status }
    url = "#{Capybara.app_host || "http://www.example.com"}#{path}"
    signature = valid ? @test_twilio.signature(url, params) : "invalid-test-signature"
    page.driver.header("X-Twilio-Signature", signature)
    bdd_request(:post, path, params)
  ensure
    page.driver.header("X-Twilio-Signature", nil)
  end

  def delivery_snapshot
    bdd_model("NotificationDelivery").order(:id).pluck(:id, :status, :provider_id)
  end
end

World(CommunityNotifications)

Before("@community_event_notifications") do
  @test_twilio = CommunityTestTwilio.new
  @original_twilio_options = Rails.configuration.x.twilio
  Rails.configuration.x.twilio = @original_twilio_options.dup
  Rails.configuration.x.twilio.client = @test_twilio
  Rails.configuration.x.twilio.auth_token = CommunityTestTwilio::AUTH_TOKEN
end

After("@community_event_notifications") do
  Rails.configuration.x.twilio = @original_twilio_options
end
