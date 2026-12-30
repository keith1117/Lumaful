require "rails_helper"

RSpec.describe "Event guest list", type: :request do
  let(:event) { create(:event, title: "Board Game Night") }

  def rsvp(name, status)
    EventRsvp.create!(event: event, user: create(:user, name: name), status: status)
  end

  def guest_names
    response.parsed_body.css("[data-guest-list] li").map(&:text)
  end

  def page_text
    response.parsed_body.text
  end

  before do
    rsvp("Alice", EventRsvp::GOING)
    rsvp("Carol", EventRsvp::MAYBE)
    rsvp("Dave", EventRsvp::NOT_GOING)
  end

  context "for a signed-in user" do
    before { sign_in create(:user) }

    it "lists only the people who are Going" do
      get event_path(event)

      expect(guest_names).to eq([ "Alice" ])
      expect(page_text).to include("1 Going · 1 Maybe")
    end

    it "shows the empty state when nobody is Going" do
      event.event_rsvps.going.delete_all

      get event_path(event)

      expect(guest_names).to be_empty
      expect(page_text).to include("No one has RSVPed yet. Be the first!")
    end
  end

  context "for a visitor" do
    it "shows the counts but no names" do
      get event_path(event)

      expect(page_text).to include("1 Going · 1 Maybe", "Sign in to see who's going")
      expect(page_text).not_to include("Alice", "Carol", "Dave")
    end
  end
end
