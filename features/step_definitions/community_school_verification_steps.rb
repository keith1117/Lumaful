module CommunitySchoolVerification
  def school_options
    Rails.configuration.x.school_verification
  end

  def school_settings_path
    bdd_path(:new_school_verification_path, "/school_verification/new")
  end

  def school_confirmation_path(token)
    "/school_verification/confirm?#{URI.encode_www_form(token: token)}"
  end

  def request_school_link(address)
    bdd_page(school_settings_path)
    fill_in "School email", with: address
    bdd_queue_now { click_on "Send verification link" }
  end

  def issue_verification_fixture(account, address = "usera@campus.test")
    school_options.approved_domains = { "campus.test" => "Example University" }
    request = bdd_model("SchoolVerificationRequest").create!(
      user: account, email: address, expires_at: 20.minutes.from_now)
    token = request.signed_id(purpose: :school_verification, expires_at: request.expires_at)
    @school_link = school_confirmation_path(token)
    @school_request = request
  end

  def verify_through_request(link)
    bdd_request(:post, "/school_verification/confirm", { token: verification_token_from(link) })
  end

  def verification_token_from(link)
    URI.decode_www_form(URI.parse(link).query).to_h.fetch("token")
  end

  def school_mail
    ActionMailer::Base.deliveries.select do |message|
      message.subject.to_s.match?(/verif/i)
    end
  end

  def verification_link_from(message)
    expect(message).not_to be_nil, "Expected a school verification email."
    html = message.html_part&.decoded || message.decoded
    links = Nokogiri::HTML.fragment(html).css("a[href]").map { |link| link["href"] }
    links += URI.extract(message.text_part&.decoded || message.decoded, %w[ http https ])
    paths = links.filter_map do |link|
      uri = URI.parse(link)
      "#{uri.path}?#{uri.query}" if uri.path == "/school_verification/confirm" && uri.query.present?
    end
    expect(paths).not_to be_empty, "Expected the verification email to contain a confirmation link."
    paths.first
  end

  def school_email_parts(address)
    local_part, domain = address.split("@", 2)
    [ local_part, domain&.downcase ]
  end

  def expect_school_confirmation_page
    expect(page).to have_current_path("/school_verification/confirm", ignore_query: true)
    expect(page).to have_button("Confirm school email")
  end

  def expect_new_school_link_message
    expect(page).to have_text(/request a new (?:verification )?link/i)
  end

  def school_snapshot(account)
    account.reload.attributes.slice("verified_school_id", "verified_school_email", "school_verified_at")
  end

  def membership_snapshot(account)
    bdd_model("CommunityMembership").where(user: account).order(:id).pluck(:id, :community_id, :status)
  end

  def verification_snapshot(account)
    [ school_snapshot(account), membership_snapshot(account) ]
  end

  def unverified_school
    expect(school_snapshot(@bdd_member).values.compact).to be_empty
  end

  def my_communities_path
    bdd_path(:my_communities_path, "/me/communities")
  end

  def test_school_for(community_name)
    community_name.start_with?("West") ? "Example College" : "Example University"
  end

  def school_community(name)
    bdd_community(name, school: test_school_for(name))
  end

  def send_community_join(name)
    community = school_community(name)
    bdd_request(:post, "/communities/#{community.id}/join")
  end

  def community_event(title, community_name)
    event = bdd_restrict(lumaful_bdd_event(title), school_community(community_name))
    bdd_update(event, starts_at: bdd_time("April 9, 2027 at 7:00 PM"),
      location: "Example University Screening Room", description: "A screening reserved for the film club.")
  end
end

World(CommunitySchoolVerification)

Before("@community_school_verification") do
  @previous_school_options = school_options
  Rails.configuration.x.school_verification = school_options.dup
  school_options.request_limit = 3
end

After("@community_school_verification") do
  Rails.configuration.x.school_verification = @previous_school_options
end

Given("my school is unverified") do
  unverified_school
end

Given("{string} is an approved domain for {string}") do |domain, school|
  school_options.approved_domains = { domain => school }
end

Given("I am signed in as {string} with a new account registered with {string}") do |name, address|
  sign_in_lumaful_member bdd_account(name, email: address)
end

Given("I received a valid verification link for my {string} email") do |school|
  issue_verification_fixture(@bdd_member, @bdd_member.email)
  school_options.approved_domains = { @bdd_member.email.split("@").last => school }
end

Given("I already have an RSVP for the public event {string}") do |title|
  @existing_school_rsvp = seed_lumaful_rsvp(@bdd_member, lumaful_bdd_event(title), "Going")
  @school_rsvp_before = @existing_school_rsvp.attributes
end

Given("I have a pending school verification request and an existing community membership") do
  bdd_verify(@bdd_member, school: "Example College")
  bdd_member_of(@bdd_member, school_community("West Film Club"))
  issue_verification_fixture(@bdd_member)
  @verification_before = verification_snapshot(@bdd_member)
end

Given("the only approved school domain is {string}") do |domain|
  school_options.approved_domains = { domain => "Example University" }
  @school_before = school_snapshot(@bdd_member)
end

Given(/^\s*"([^"]+)" (?:has a valid pending link|received a valid link) for their school email$/) do |name|
  issuer = bdd_account(name)
  issue_verification_fixture(issuer)
  @school_link_owner = issuer
  @owner_verification_before = verification_snapshot(issuer)
end

Given(/^I have (?:an unused|a valid) verification link for "([^"]+)"$/) do |address|
  issue_verification_fixture(@bdd_member, address)
end

Given("I requested a new verification link for {string}") do |address|
  @old_school_link = @school_link
  bdd_update(@school_request, replaced_at: Time.current)
  issue_verification_fixture(@bdd_member, address)
  @verification_before = verification_snapshot(@bdd_member)
end

Given("I am signed in as {string} and verified for {string}") do |name, school|
  sign_in_lumaful_member bdd_verify(bdd_account(name), school: school)
end

Given("{string} is a community for students verified for {string}") do |name, school|
  bdd_community(name, school: school)
end

Given("{string} has an active membership in {string}") do |name, community|
  account = bdd_verify(bdd_account(name), school: test_school_for(community))
  bdd_member_of(account, school_community(community))
end

Given("I am signed in as {string} and my school status is {string}") do |name, status|
  account = bdd_account(name)
  bdd_verify(account, school: status.delete_prefix("verified for ")) unless status == "unverified"
  sign_in_lumaful_member(account)
end

Given("{string} is verified for {string}") do |name, school|
  bdd_verify(bdd_account(name), school: school)
end

Given("{string} and {string} each have an active membership in {string}") do |first, second, community|
  [ first, second ].each { |name| bdd_member_of(bdd_account(name), school_community(community)) }
end

Given("I am an active member of {string}") do |community|
  bdd_member_of(@bdd_member, school_community(community))
end

Given("{string} has the restricted event {string} with these details") do |community, title, table|
  details = table.rows_hash
  bdd_update(community_event(title, community),
    starts_at: bdd_time(details.fetch("Starts at")),
    location: details.fetch("Location"),
    description: details.fetch("Description"))
end

Given("I am signed in as {string} and my access to {string} is {string}") do |name, community, access|
  account = bdd_account(name)
  case access
  when "verified for Example University but no active membership"
    bdd_verify(account)
  when "existing membership but no verified school"
    bdd_member_of(account, school_community(community))
  when "verified for another school with a membership"
    bdd_verify(account, school: "Example College")
    bdd_member_of(account, school_community(community))
  else
    raise ArgumentError, "Unknown school access state: #{access}"
  end
  sign_in_lumaful_member(account)
end

Given("{string} is restricted to {string}") do |title, community|
  community_event(title, community)
end

Given("I can view {string} as a member of {string}") do |title, community|
  bdd_member_of(@bdd_member, school_community(community))
  community_event(title, community)
end

Given("I am allowed to make another request") do
  expect(bdd_model("SchoolVerificationRequest").where(user: @bdd_member).count).to be < school_options.request_limit
end

Given("I already used my verification link to confirm my school") do
  request = issue_verification_fixture(@bdd_member)
  bdd_verify(@bdd_member)
  bdd_update(request, used_at: Time.current)
  @verification_before = verification_snapshot(@bdd_member)
end

Given("I have reached the configured request limit") do
  school_options.request_limit.times do
    @school_request&.update!(replaced_at: Time.current)
    issue_verification_fixture(@bdd_member)
  end
end

Given("my last verification link is still valid") do
  expect(@school_request.expires_at).to be > Time.current
  expect(@school_request.replaced_at).to be_nil
  @verification_mail_count = school_mail.count
end

When("I request a school verification link for {string}") do |address|
  request_school_link(address)
end

When("I open my school settings") do
  bdd_page(school_settings_path)
end

When("I open my verification link before it expires") do
  visit @school_link
end

When("I confirm from the verification page") do
  click_on "Confirm school email"
end

When(/^I try to confirm my verification link (after its token is changed|exactly when it expires|after it expires)$/) do |condition|
  link = @school_link
  case condition
  when "after its token is changed"
    link = school_confirmation_path("invalid-test-token")
  when "exactly when it expires"
    travel_to @school_request.expires_at
  when "after it expires"
    travel_to(@school_request.expires_at + 1.minute)
  end
  verify_through_request(link)
end

When("I try to confirm the verification link issued to {string}") do |name|
  expect(@school_link_owner.name).to eq(name)
  @verification_before = verification_snapshot(@bdd_member)
  verify_through_request(@school_link)
end

When("I try to confirm the link for the old address") do
  verify_through_request(@old_school_link)
end

When("I find {string} in the list of communities I can join") do |name|
  bdd_page(bdd_path(:communities_path, "/communities"))
  click_link name, exact: true
end

When(/^I join "([^"]+)"( again)?$/) do |name, again|
  bdd_page(community_path(school_community(name))) if again
  click_on "Join community"
end

When("I reload my joined communities") do
  bdd_page(my_communities_path)
  refresh
end

When("I open my joined communities") do
  bdd_page(my_communities_path)
end

When(/^I request to join "([^"]+)"(?: again)?$/) do |name|
  send_community_join(name)
end

When("I leave {string}") do |name|
  bdd_page(my_communities_path)
  within(find("[data-community-membership]", text: name)) { click_on "Leave community" }
end

When("I open the event list") do
  bdd_page(events_path)
end

When("I request the JSON event list") do
  bdd_page("/api/v1/events")
  @json_event_rows = JSON.parse(page.body)
end

When("I open the details for {string}") do |title|
  bdd_page(event_path(Event.find_by!(title: title)))
end

When("I open the event list and request its JSON response") do
  bdd_page(events_path)
  @school_list_page = Capybara.string(page.html)
  bdd_page("/api/v1/events")
  @json_event_rows = JSON.parse(page.body)
end

When("I request the details of {string} from the events API") do |title|
  event = Event.find_by!(title: title)
  visit "/api/v1/events/#{event.id}"
end

When("I join {string} again and open {string}") do |community, title|
  send_community_join(community)
  expect(page.status_code).to be_between(200, 399)
  visit event_path(Event.find_by!(title: title))
end

When("I request another verification link for {string}") do |address|
  @old_school_link = @school_link
  email_count = school_mail.count
  request_school_link(address)
  expect(school_mail.count).to eq(email_count + 1)
  @school_link = verification_link_from(school_mail.last)
  expect(@school_link).not_to eq(@old_school_link)
end

When("I try to confirm with the first link") do
  verify_through_request(@old_school_link)
end

When(/^I confirm with the (?:new|last permitted) link before it expires$/) do
  bdd_page(@school_link)
  click_on "Confirm school email"
end

When("I try to confirm my school with the same link again") do
  verify_through_request(@school_link)
end

When("I open the link issued to {string}") do |name|
  expect(@school_link_owner.name).to eq(name)
  visit @school_link
end

When("I sign in as {string} before the link expires") do |name|
  bdd_submit_sign_in(bdd_account(name))
end

When("I try to request another verification link through the API") do
  bdd_queue_now do
    bdd_request(:post, "/api/v1/school_verification/request_link", { email: "usera@campus.test" }, json: true)
  end
end

When("I request another link from my school settings") do
  request_school_link("usera@campus.test")
end

Then("the school settings page should confirm that the email was sent") do
  expect(page).to have_text(/verification (?:email|link) (?:was )?sent/i)
end

Then("I should receive one email with my verification link") do
  expect(school_mail.size).to eq(1)
  @school_link = verification_link_from(school_mail.first)
end

Then("exactly one verification email with a link that expires should go to {string}, ignoring case in the domain") do |address|
  messages = school_mail
  expect(messages.size).to eq(1)
  expect(messages.first.to.map { |recipient| school_email_parts(recipient) }).to eq([ school_email_parts(address) ])

  link = verification_link_from(messages.first)
  model = bdd_model("SchoolVerificationRequest")
  request = model.find_signed(verification_token_from(link), purpose: :school_verification)
  expect(request).not_to be_nil, "Expected the emailed verification link to be valid before expiration."
  expect(request.user_id).to eq(@bdd_member.id)
  expect(school_email_parts(request.email)).to eq(school_email_parts(address))
  expect(request.expires_at).to be > Time.current

  visit link
  expect_school_confirmation_page
  travel_to(request.expires_at) do
    click_button "Confirm school email"
    expect_new_school_link_message
  end
end

Then("my school should still be unverified") do
  unverified_school
end

Then("they should show that my school is unverified") do
  expect(find("[data-school-verification-status]")).to have_text("Unverified", exact: true)
  unverified_school
end

Then("I should be on the school confirmation page") do
  expect_school_confirmation_page
end

Then(/^my school settings should (?:still )?show "([^"]+)" as verified(?: after I reload them)?$/) do |school|
  bdd_page(school_settings_path)
  expect(find("[data-school-verification-status]")).to have_text("Verified", exact: true)
  expect(find("[data-verified-school]")).to have_text(school, exact: true)
  expect(@bdd_member.reload.verified_school_id).to eq(bdd_school(school).id)
  expect(@bdd_member.school_verified_at).to be_present
end

Then("my role should still be {string}") do |role|
  expect(@bdd_member.reload.role.to_s.humanize).to eq(role)
end

Then("I should not have joined any school communities") do
  expect(bdd_memberships(@bdd_member)).to be_empty
end

Then("my RSVP for {string} should be unchanged") do |title|
  expect(@existing_school_rsvp.reload.event.title).to eq(title)
  expect(@existing_school_rsvp.attributes).to eq(@school_rsvp_before)
end

Then("I should be told I can request a new link") do
  expect_new_school_link_message
end

Then(/^my (?:school verification and community memberships|school verification and memberships|saved verification time and community memberships) should be unchanged$/) do
  expect(verification_snapshot(@bdd_member)).to eq(@verification_before)
end

Then("I should see a validation message for the school email") do
  expect(page).to have_text(/valid school email|approved (?:school )?domain/i)
end

Then("no verification email should be sent") do
  expect(school_mail).to be_empty
end

Then("my school verification should be unchanged") do
  expect(school_snapshot(@bdd_member)).to eq(@school_before)
end

Then("I should see a general message that the link is invalid") do
  expect(page).to have_text(/(?:link is invalid|invalid verification link)/i)
end

Then("the school verification and memberships of both accounts should be unchanged") do
  expect(verification_snapshot(@bdd_member)).to eq(@verification_before)
  expect(verification_snapshot(@school_link_owner)).to eq(@owner_verification_before)
end

Then("I should see confirmation that I joined {string}") do |community|
  expect(page).to have_text(/joined #{Regexp.escape(community)}/i)
end

Then("my list should show {string} exactly once") do |community|
  expect(page).to have_link(community, exact: true, count: 1)
  expect(bdd_memberships(@bdd_member).where(community_id: school_community(community).id).count).to eq(1)
end

Then(/^my list should not (?:show|contain) "([^"]+)"$/) do |community|
  expect(page).to have_no_text(community)
end

Then("I should see an explanation of the school requirement") do
  expect(page).to have_text(/verified school|verify your school/i)
end

Then("the request should create no membership for me in {string}") do |community|
  memberships = bdd_model("CommunityMembership").where(user: @bdd_member, community_id: school_community(community).id)
  expect(memberships).to be_empty
end

Then("I should see confirmation that I left {string}") do |community|
  expect(page).to have_text(/left #{Regexp.escape(community)}/i)
end

Then("{string} should still see {string} in their joined communities") do |name, community|
  first_account = @bdd_member
  sign_in_lumaful_member bdd_account(name)
  bdd_page(my_communities_path)
  expect(page).to have_link(community, exact: true)
  sign_in_lumaful_member(first_account)
end

Then("the page should show {string} in the results") do |title|
  event = Event.find_by!(title: title)
  expect(page).to have_text(title)
  expect(page).to have_link(href: event_path(event))
end

Then("the results should include {string}") do |title|
  expect(@json_event_rows).to include(a_hash_including("title" => title))
end

Then("I should see these event details") do |table|
  table.rows_hash.each_value { |value| expect(page).to have_text(value) }
end

Then("both results should show {string}") do |title|
  expect(@school_list_page).to have_text(title)
  expect(@json_event_rows).to include(a_hash_including("title" => title))
end

Then("neither result should show {string}") do |title|
  event = Event.find_by!(title: title)
  bdd_expect_hidden(@school_list_page, event)
  identifiers = @json_event_rows.map { |row| row["id"].to_s }
  expect(identifiers).not_to include(event.id.to_s)
  expect(@json_event_rows).not_to include(a_hash_including("title" => title))
end

Then(/^I should see that the (?:first )?link is no longer usable$/) do
  expect(page).to have_text(/(?:link is invalid|link is no longer usable|link was replaced)/i)
end

Then("I should be told to try again later") do
  expect(page).to have_text(/try again later/i)
end

Then("no additional verification email should be sent") do
  expect(school_mail.size).to eq(@verification_mail_count)
end
