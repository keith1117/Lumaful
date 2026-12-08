require "rails_helper"

RSpec.describe "Event check-in", type: :request do
  let(:host) { create(:user, name: "Host") }
  let(:event) { create(:event, user: host, title: "Campus Social") }
  let!(:alex) { going(name: "Alex Kim", email: "alex@campus.test") }
  let!(:sam) { going(name: "Sam Lee", email: "sam@campus.test") }

  def going(name:, email:, on: event)
    EventRsvp.create!(event: on, user: create(:user, name: name, email: email),
      status: EventRsvp::GOING, admission_state: "confirmed")
  end

  def listed_emails
    response.parsed_body.css("table#attendee-list td.attendee-email").map(&:text)
  end

  def checked_in_count
    response.parsed_body.at_css("#checked-in-count")&.text
  end

  def check_in(rsvp)
    post event_check_ins_path(event), params: { event_rsvp_id: rsvp.id }
  end

  describe "GET /events/:event_id/check_ins" do
    context "as the event's host" do
      before { sign_in host }

      it "lists every Going attendee with their RSVP state and check-in status" do
        get event_check_ins_path(event)

        expect(response).to have_http_status(:ok)
        expect(listed_emails).to contain_exactly("alex@campus.test", "sam@campus.test")
        row = response.parsed_body.css("table#attendee-list tbody tr").find { |tr| tr.text.include?("alex@campus.test") }
        expect(row.at_css(".rsvp-state").text).to eq("Going")
        expect(row.at_css(".check-in-status").text).to eq("Not checked in")
        expect(checked_in_count).to eq("0")
      end

      it "leaves out people who said Maybe or Can't Go" do
        EventRsvp.create!(event: event, user: create(:user, email: "maybe@campus.test"), status: EventRsvp::MAYBE)

        get event_check_ins_path(event)

        expect(listed_emails).not_to include("maybe@campus.test")
      end

      it "shows when a Going attendee is waitlisted or waiting for approval, without a Check in button" do
        alex.update!(admission_state: "waitlisted")
        sam.update!(admission_state: "pending")

        get event_check_ins_path(event)

        rows = response.parsed_body.css("table#attendee-list tbody tr")
        alex_row = rows.find { |tr| tr.text.include?("alex@campus.test") }
        sam_row = rows.find { |tr| tr.text.include?("sam@campus.test") }
        expect(alex_row.at_css(".rsvp-state").text).to eq("Going (waitlisted)")
        expect(sam_row.at_css(".rsvp-state").text).to eq("Going (pending approval)")
        expect(alex_row.css("button").map(&:text)).not_to include("Check in")
        expect(sam_row.css("button").map(&:text)).not_to include("Check in")
      end

      it "offers Check in to a confirmed attendee" do
        get event_check_ins_path(event)

        row = response.parsed_body.css("table#attendee-list tbody tr").find { |tr| tr.text.include?("alex@campus.test") }
        expect(row.css("button").map(&:text)).to include("Check in")
      end

      it "counts attendees who have already arrived" do
        alex.check_in

        get event_check_ins_path(event)

        expect(checked_in_count).to eq("1")
      end

      it "filters the list by name or email" do
        get event_check_ins_path(event), params: { q: "sam@" }

        expect(listed_emails).to eq([ "sam@campus.test" ])
        expect(response.body).to include('value="sam@"')
      end

      it "says so when no attendee matches" do
        get event_check_ins_path(event), params: { q: "Nobody Here" }

        expect(listed_emails).to be_empty
        expect(response.body).to include("No matching attendees")
      end
    end

    it "sends a visitor to sign in" do
      get event_check_ins_path(event)

      expect(response).to redirect_to(new_user_session_path)
    end

    it "denies an attendee without showing the roster" do
      sign_in alex.user

      get event_check_ins_path(event)

      expect(response).to have_http_status(:forbidden)
      expect(response.body).to include("Access denied")
      expect(response.body).not_to include("sam@campus.test")
    end

    it "denies the host of a different event" do
      sign_in create(:event).user

      get event_check_ins_path(event)

      expect(response).to have_http_status(:forbidden)
    end
  end

  describe "POST /events/:event_id/check_ins" do
    context "as the event's host" do
      before { sign_in host }

      it "checks the attendee in and returns to the check-in page" do
        check_in(alex)

        expect(response).to redirect_to(event_check_ins_path(event))
        expect(alex.reload).to be_checked_in
        follow_redirect!
        expect(response.body).to include("Alex Kim checked in.")
        expect(checked_in_count).to eq("1")
      end

      it "keeps the first arrival time when the same attendee is sent again" do
        check_in(alex)
        first_arrival = alex.reload.checked_in_at

        check_in(alex)

        expect(alex.reload.checked_in_at).to eq(first_arrival)
        expect(event.event_rsvps.checked_in.count).to eq(1)
      end

      it "refuses an RSVP that is not eligible" do
        alex.update!(status: EventRsvp::MAYBE)

        check_in(alex)
        follow_redirect!

        expect(response.body).to include("Attendee is not eligible for check-in")
        expect(alex.reload).not_to be_checked_in
      end

      it "refuses an RSVP from a different event" do
        stranger = going(name: "Other Alex", email: "other@campus.test", on: create(:event))

        check_in(stranger)

        expect(response).to have_http_status(:not_found)
        expect(response.body).to include("Attendee not found for this event")
        expect(stranger.reload).not_to be_checked_in
      end

      it "reports a failed save instead of a successful check-in" do
        allow_any_instance_of(EventRsvp).to receive(:save).and_return(false)

        check_in(alex)
        follow_redirect!

        expect(response.body).to include("Unable to check in attendee")
        expect(response.body).not_to include("Alex Kim checked in.")
        expect(alex.reload).not_to be_checked_in
      end
    end

    it "sends a visitor to sign in without checking anyone in" do
      check_in(alex)

      expect(response).to redirect_to(new_user_session_path)
      expect(alex.reload).not_to be_checked_in
    end

    it "denies an attendee checking someone in" do
      sign_in alex.user

      check_in(sam)

      expect(response).to have_http_status(:forbidden)
      expect(response.body).to include("Access denied")
      expect(sam.reload).not_to be_checked_in
    end
  end
end
