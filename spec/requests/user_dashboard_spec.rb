require "rails_helper"

RSpec.describe "User dashboard", type: :request do
  let(:password) { "CampusExample123!" }
  let(:member) { User.create!(name: "Avery Member", email: "avery@example.test", password: password) }
  let(:other_host) { User.create!(name: "Morgan Host", email: "morgan@example.test") }

  it "redirects a guest to the sign-in page" do
    get dashboard_path

    expect(response).to redirect_to(new_user_session_path)
  end

  it "lists only the member's hosted events and links to their edit pages" do
    hosted_event = create_event("Campus Mixer", owner: member)
    create_event("Other Host's Event", owner: other_host)

    open_dashboard

    expect(response).to have_http_status(:ok)
    hosting = dashboard_section("hosting")
    expect(hosting.text).to include("Campus Mixer")
    expect(hosting.text).not_to include("Other Host's Event")
    edit_links = hosting.css("a").map { |link| [ link.text, link["href"] ] }
    expect(edit_links).to eq([ [ "Edit Event", edit_event_path(hosted_event) ] ])
  end

  it "keeps ended and canceled events in Hosting without edit links" do
    ended_event = create_event("Alumni Panel", owner: member)
    ended_event.update_columns(starts_at: 2.days.ago, ends_at: 1.day.ago)
    canceled_event = create_event("Club Night", owner: member)
    canceled_event.cancel!

    open_dashboard

    hosting = dashboard_section("hosting")
    [ ended_event, canceled_event ].each do |event|
      row = hosting.at_css("[data-event-id='#{event.id}']")
      expect(row).to be_present
      expect(row.text).to include(event.title)
      expect(row.at_css("a[href='#{edit_event_path(event)}']")).to be_nil
    end
  end

  it "lists only the member's visible upcoming Going and Maybe events in start-time order" do
    later = create_event("Design Meetup", owner: other_host, starts_at: 12.days.from_now)
    sooner = create_event("Running Club", owner: other_host)
    past = create_event("Alumni Panel", owner: other_host)
    past.update_columns(starts_at: 2.days.ago)
    declined = create_event("Film Night", owner: other_host)
    private_event = create_event("Members Only", owner: other_host, visibility: 1)
    other_event = create_event("Study Group", owner: other_host)
    other_attendee = User.create!(name: "Casey Attendee", email: "casey@example.test")

    member.event_rsvps.create!(event: later, status: 1)
    member.event_rsvps.create!(event: sooner, status: 0)
    member.event_rsvps.create!(event: past, status: 0)
    member.event_rsvps.create!(event: declined, status: 2)
    member.event_rsvps.create!(event: private_event, status: 0)
    other_attendee.event_rsvps.create!(event: other_event, status: 0)

    open_dashboard

    attending = dashboard_section("attending")
    expect(attending).not_to be_nil
    rows = attending.css("[data-event-id]")
    expect(rows.map { |row| row["data-event-id"].to_i }).to eq([ sooner.id, later.id ])
    expect(rows[0].text).to include("Going")
    expect(rows[1].text).to include("Maybe")
  end

  it "shows separate empty messages for Hosting and Attending" do
    open_dashboard

    expect(dashboard_section("hosting").text).to include("You are not hosting any events.")
    expect(dashboard_section("attending").text).to include("You have no upcoming RSVPs.")
  end

  it "links each attendance response to its own event's RSVP panel" do
    mixer = create_event("Campus Mixer", owner: other_host)
    meetup = create_event("Design Meetup", owner: other_host, starts_at: 12.days.from_now)
    member.event_rsvps.create!(event: mixer, status: 0)
    member.event_rsvps.create!(event: meetup, status: 1)

    open_dashboard

    links = dashboard_section("attending").css("a").map { |link| [ link.text, link["href"] ] }
    expect(links).to eq([
      [ "Change RSVP", event_path(mixer, anchor: "rsvp_event_#{mixer.id}") ],
      [ "Change RSVP", event_path(meetup, anchor: "rsvp_event_#{meetup.id}") ]
    ])

    get event_path(meetup)

    expect(response).to have_http_status(:ok)
    panel = Nokogiri::HTML(response.body).at_css("#rsvp_event_#{meetup.id}")
    expect(panel).to be_present
    expect(panel.text).to include("Your RSVP: Maybe")
    expect(panel.css("button").map(&:text)).to eq([ "Going", "Maybe", "Can't Go" ])
    expect(panel.at_css('button[aria-pressed="true"]').text).to eq("Maybe")
  end

  it "keeps a canceled event in Attending without a Change RSVP link" do
    event = create_event("Campus Mixer", owner: other_host)
    event.update!(status: :canceled)
    member.event_rsvps.create!(event: event, status: 0)

    open_dashboard

    attending = dashboard_section("attending")
    expect(attending.text).to include(event.title)
    expect(attending.css("a").map(&:text)).not_to include("Change RSVP")
  end

  def create_event(title, owner:, starts_at: 10.days.from_now, visibility: 0)
    owner.events.create!(title: title, starts_at: starts_at, visibility: visibility, location: "Campus Center")
  end

  def open_dashboard
    post user_session_path, params: { user: { email: member.email, password: password } }
    expect(response).to have_http_status(:redirect)

    get dashboard_path
  end

  def dashboard_section(name)
    Nokogiri::HTML(response.body).at_css("##{name}-events")
  end
end
