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
