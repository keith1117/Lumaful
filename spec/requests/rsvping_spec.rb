require "rails_helper"

RSpec.describe "RSVPing to events", type: :request do
  let(:host) { create(:user) }
  let(:member) { create(:user) }
  let(:event) { create(:event, user: host, title: "Board Game Night") }

  def rsvp_buttons
    response.parsed_body.css("form[action='#{event_attendance_path(event)}'] button")
  end

  def pressed_labels
    rsvp_buttons.select { |button| button["aria-pressed"] == "true" }.map(&:text)
  end

  def page_text
    response.parsed_body.text
  end

  context "as a signed-in member" do
    before { sign_in member }

    it "offers Going, Maybe and Can't Go with nothing chosen yet" do
      get event_path(event)

      expect(rsvp_buttons.map(&:text)).to eq([ "Going", "Maybe", "Can't Go" ])
      expect(pressed_labels).to be_empty
      expect(page_text).to include("0 Going · 0 Maybe")
    end

    it "records a Going RSVP and shows it on the event page" do
      put event_attendance_path(event), params: { status: "going" }

      expect(event.rsvp_for(member).status).to eq(EventRsvp::GOING)
      expect(response).to redirect_to(event_path(event))
      follow_redirect!
      expect(page_text).to include("You're going!", "Your RSVP: Going", "1 Going · 0 Maybe")
      expect(pressed_labels).to eq([ "Going" ])
    end

    it "puts the RSVP buttons in a section the dashboard can link to" do
      get event_path(event)

      section = response.parsed_body.at_css("section##{ActionView::RecordIdentifier.dom_id(event, :rsvp)}")
      expect(section).to be_present
      expect(section.css("button").map(&:text)).to eq([ "Going", "Maybe", "Can't Go" ])
    end
  end

  context "when the member already has an RSVP" do
    before do
      sign_in member
      EventRsvp.create!(event: event, user: member, status: EventRsvp::GOING)
    end

    it "updates that RSVP instead of adding a second one" do
      put event_attendance_path(event), params: { status: "not_going" }
      follow_redirect!

      expect(event.event_rsvps.where(user: member).count).to eq(1)
      expect(event.rsvp_for(member).status).to eq(EventRsvp::NOT_GOING)
      expect(page_text).to include("Your RSVP was updated.", "Your RSVP: Can't Go", "0 Going · 0 Maybe")
      expect(pressed_labels).to eq([ "Can't Go" ])
    end
  end

  context "when a double-tap saves the same RSVP first" do
    before do
      sign_in member
      allow_any_instance_of(EventAttendance).to receive(:respond).and_wrap_original do |original, *args|
        EventRsvp.create!(event: event, user: member, status: EventRsvp::GOING, admission_state: "confirmed")
        original.call(*args)
      end
    end

    it "tells the member their RSVP was updated" do
      put event_attendance_path(event), params: { status: "going" }
      follow_redirect!

      expect(event.event_rsvps.where(user: member).count).to eq(1)
      expect(page_text).to include("Your RSVP was updated.")
      expect(page_text).not_to include("You're going!")
    end
  end

  context "when Going doesn't confirm a spot" do
    before { sign_in member }

    it "says the member is on the waitlist when the event is full" do
      event.update!(capacity: 1)
      EventRsvp.create!(event: event, user: create(:user), status: EventRsvp::GOING, admission_state: "confirmed")

      put event_attendance_path(event), params: { status: "going" }
      follow_redirect!

      expect(page_text).to include("You're on the waitlist.")
      expect(page_text).not_to include("You're going!")
    end

    it "says the host will review the RSVP when approval is required" do
      event.update!(approval_required: true)

      put event_attendance_path(event), params: { status: "going" }
      follow_redirect!

      expect(page_text).to include("The host will review your RSVP.")
      expect(page_text).not_to include("You're going!")
    end
  end

  context "when RSVPs are closed" do
    before { sign_in member }

    let(:started_event) do
      build(:event, user: host, starts_at: 1.hour.ago).tap { |started| started.save!(validate: false) }
    end

    it "shows a canceled event's RSVP buttons disabled with a notice" do
      EventRsvp.create!(event: event, user: member, status: EventRsvp::GOING)
      event.cancel!

      get event_path(event)

      expect(page_text).to include("This event was canceled.")
      expect(rsvp_buttons.map(&:text)).to eq([ "Going", "Maybe", "Can't Go" ])
      expect(rsvp_buttons).to all(have_attributes(attributes: include("disabled")))
    end

    it "refuses to change an RSVP to a canceled event" do
      EventRsvp.create!(event: event, user: member, status: EventRsvp::GOING)
      event.cancel!

      put event_attendance_path(event), params: { status: "not_going" }

      expect(response).to redirect_to(event_path(event))
      expect(flash[:alert]).to eq("RSVPs are closed for this event.")
      expect(event.rsvp_for(member).status).to eq(EventRsvp::GOING)
    end

    it "hides the RSVP buttons once the event has started" do
      get event_path(started_event)

      expect(response.parsed_body.css("form[action='#{event_attendance_path(started_event)}'] button")).to be_empty
    end

    it "refuses a new RSVP once the event has started" do
      put event_attendance_path(started_event), params: { status: "going" }
      follow_redirect!

      expect(page_text).to include("RSVPs are closed for this event.")
      expect(started_event.event_rsvps).to be_empty
    end
  end

  context "as a visitor" do
    it "sees the RSVP buttons" do
      get event_path(event)

      expect(rsvp_buttons.map(&:text)).to eq([ "Going", "Maybe", "Can't Go" ])
    end

    it "is asked to sign in, and no RSVP is recorded" do
      put event_attendance_path(event), params: { status: "going" }

      expect(response).to redirect_to(new_user_session_path)
      expect(event.event_rsvps).to be_empty
      follow_redirect!
      expect(page_text).to include("You need to sign in to RSVP.")
    end

    it "returns to the event after signing in" do
      password = "CampusExample123!"
      visitor = create(:user, password: password)

      put event_attendance_path(event), params: { status: "going" }
      post user_session_path, params: { user: { email: visitor.email, password: password } }

      expect(response).to redirect_to(event_path(event))
    end
  end

  context "through the JSON API without signing in" do
    let(:missing_event_id) { Event.maximum(:id).to_i + 1 }

    it "gets a 401 when RSVPing to an existing event, and no RSVP is recorded" do
      put api_v1_event_rsvp_path(event_id: event.id), params: { status: "going" }, as: :json

      expect(response).to have_http_status(:unauthorized)
      expect(event.event_rsvps).to be_empty
    end

    it "gets a 401 when RSVPing to an event that doesn't exist" do
      put api_v1_event_rsvp_path(event_id: missing_event_id), params: { status: "going" }, as: :json

      expect(response).to have_http_status(:unauthorized)
    end

    it "gets a 401 when approving a guest for an existing event" do
      patch api_v1_event_guest_path(event_id: event.id, id: 1), params: { admission_state: "confirmed" }, as: :json

      expect(response).to have_http_status(:unauthorized)
    end

    it "gets a 401 when approving a guest for an event that doesn't exist" do
      patch api_v1_event_guest_path(event_id: missing_event_id, id: 1), params: { admission_state: "confirmed" }, as: :json

      expect(response).to have_http_status(:unauthorized)
    end
  end

  context "as the host" do
    before { sign_in host }

    it "shows the counts without RSVP buttons" do
      get event_path(event)

      expect(page_text).to include("0 Going · 0 Maybe")
      expect(rsvp_buttons).to be_empty
    end
  end
end
