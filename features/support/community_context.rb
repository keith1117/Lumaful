require "active_job/test_helper"
require "active_support/testing/time_helpers"
require "rspec/expectations"
require "uri"

module CommunityBddContext
  PASSWORD = "CampusExample123!".freeze
  ZONE = "America/New_York".freeze
  RSVP_VALUES = {
    "going" => 1, "maybe" => 2, "can't go" => 3, "pending" => 4,
    "waitlisted" => 5, "declined" => 6, "withdrawn" => 7
  }.freeze

  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers

  def bdd_model(name)
    model = name.safe_constantize
    expect(model&.table_exists?).to be(true), "This scenario needs the #{name} model and its table."
    model
  end

  def bdd_update(record, **attributes)
    missing = attributes.keys.reject { |attribute| record.has_attribute?(attribute) }
    expect(missing).to be_empty, "#{record.class} needs these fields for this scenario: #{missing.join(', ')}."
    record.update!(attributes)
    record
  end

  def bdd_time(value)
    Time.find_zone!(ZONE).parse(value)
  end

  def bdd_account(name, email: nil)
    User.find_by(name: name) || User.create!(
      name: name,
      email: email || "#{name.parameterize}@example.test",
      **(User.method_defined?(:password=) ? { password: PASSWORD, password_confirmation: PASSWORD } : {})
    )
  end

  def bdd_sign_in(account)
    bdd_sign_out
    bdd_page(bdd_login_path)
    bdd_submit_sign_in(account)
  end

  def bdd_submit_sign_in(account)
    fill_in "Email", with: account.email
    fill_in "Password", with: PASSWORD
    click_button "Log in"

    signed_in_account = page.driver.request.env["warden"]&.user(:user)
    expect(signed_in_account&.id).to eq(account.id), "Expected the browser to be signed in as #{account.name}."
    @bdd_member = account
  end

  def bdd_sign_out
    Capybara.reset_sessions!
    @bdd_member = nil
  end

  def bdd_login_path
    routes = Rails.application.routes.url_helpers
    expect(routes).to respond_to(:new_user_session_path), "Expected a sign-in route for this scenario."
    routes.new_user_session_path
  end

  def bdd_path(helper, fallback, *arguments)
    routes = Rails.application.routes.url_helpers
    routes.respond_to?(helper) ? routes.public_send(helper, *arguments) : fallback
  end

  def bdd_request(method, path, params = {}, json: false)
    if json
      page.driver.browser.submit(method, path, params.to_json, content_type: "application/json")
    else
      page.driver.submit(method, path, params)
    end
  end

  def bdd_page(path)
    visit path
    expect(page.status_code).to eq(200), "Expected #{path} to open (HTTP 200), got HTTP #{page.status_code}."
  end

  def bdd_event(title)
    Event.find_by(title: title) || Event.create!(
      title: title,
      user: bdd_account("Event Host"),
      starts_at: bdd_time("April 8, 2027 at 6:00 PM"),
      location: "Room 204",
      visibility: Event.defined_enums.fetch("visibility", {}).fetch("public", 0)
    )
  end

  def bdd_rsvp_status(status)
    key = status.downcase
    key = "going" if key == "confirmed"
    values = EventRsvp.defined_enums["status"]
    return RSVP_VALUES.fetch(key) if values.nil?

    alternatives = { "going" => %w[confirmed going], "can't go" => %w[cant_go declined], "pending" => %w[pending pending_approval] }
    alternatives.fetch(key, [ key ]).find { |name| values.key?(name) } ||
      raise(KeyError, "The RSVP model needs a status for #{status}.")
  end

  def bdd_rsvp(account, event, status)
    record = EventRsvp.find_or_initialize_by(user: account, event: event)
    record.status = bdd_rsvp_status(status)
    record.save!
    record
  end

  def bdd_school(name)
    bdd_model("School").find_or_create_by!(name: name)
  end

  def bdd_community(name, school: "Example University")
    bdd_model("Community").find_or_create_by!(name: name, school: bdd_school(school))
  end

  def bdd_verify(account, school: "Example University", email: nil)
    domain = school == "Example University" ? "campus.test" : "college.test"
    bdd_update(account,
      verified_school_id: bdd_school(school).id,
      verified_school_email: email || "#{account.name.parameterize}@#{domain}",
      school_verified_at: Time.current)
  end

  def bdd_memberships(account)
    bdd_model("CommunityMembership").where(user: account, status: :active)
  end

  def bdd_member_of(account, community)
    row = bdd_model("CommunityMembership").find_or_initialize_by(user: account, community: community)
    row.update!(status: :active)
    row
  end

  def bdd_restrict(event, community)
    @bdd_restricted_event = event
    bdd_update(event,
      community_id: community.id,
      visibility: Event.defined_enums.fetch("visibility", {}).fetch("community", 1))
  end

  def bdd_expect_hidden(container, event)
    expect(container).to have_no_text(event.title)
    expect(container).to have_no_text(event.location) if event.location.present?
    if event.respond_to?(:description) && event.description.present?
      expect(container).to have_no_text(event.description)
    end
    expect(container).to have_no_text(event.starts_at.in_time_zone(ZONE).strftime("%B %-d, %Y at %-I:%M %p")) if event.starts_at
    expect(container).to have_no_link(href: event_path(event))
  end

  def bdd_queue_now
    yield if block_given?
    perform_enqueued_jobs(at: Time.current)
  end
end

World(RSpec::Matchers, CommunityBddContext)

community_features = "@community_saved_events or @community_school_verification or @community_event_notifications"

Before(community_features) do
  Capybara.current_driver = :rack_test
  @previous_bdd_queue = ActiveJob::Base.queue_adapter
  ActiveJob::Base.queue_adapter = :test unless @previous_bdd_queue.is_a?(ActiveJob::QueueAdapters::TestAdapter)
  clear_enqueued_jobs
  clear_performed_jobs
  ActionMailer::Base.deliveries.clear
  travel_to bdd_time("April 1, 2027 at 12:00 PM")
end

After(community_features) do
  travel_back
  clear_enqueued_jobs
  clear_performed_jobs
  ActiveJob::Base.queue_adapter = @previous_bdd_queue
  ActionMailer::Base.deliveries.clear
end
