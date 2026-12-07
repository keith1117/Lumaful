require "rails_helper"

RSpec.describe EventRsvp, "responses", type: :model do
  let(:event) { create(:event) }

  describe "one RSVP per member per event" do
    subject { EventRsvp.new(event: event, user: create(:user), status: EventRsvp::GOING) }

    it { is_expected.to validate_uniqueness_of(:user_id).scoped_to(:event_id) }
    it { is_expected.to have_db_index(%i[ event_id user_id ]).unique }

    it "refuses a second RSVP even if the validation is skipped" do
      member = create(:user)
      EventRsvp.create!(event: event, user: member, status: EventRsvp::GOING)
      duplicate = EventRsvp.new(event: event, user: member, status: EventRsvp::MAYBE)

      expect { duplicate.save!(validate: false) }.to raise_error(ActiveRecord::RecordNotUnique)
    end

    it "lets the same member RSVP to different events" do
      member = create(:user)
      EventRsvp.create!(event: event, user: member, status: EventRsvp::GOING)

      expect(EventRsvp.new(event: create(:event), user: member, status: EventRsvp::GOING)).to be_valid
    end
  end

  describe "#label" do
    it "names each response the way the RSVP buttons do" do
      labels = [ EventRsvp::GOING, EventRsvp::MAYBE, EventRsvp::NOT_GOING ].map do |status|
        EventRsvp.new(status: status).label
      end

      expect(labels).to eq([ "Going", "Maybe", "Can't Go" ])
    end
  end

  describe "Event#rsvp_for" do
    it "finds the member's RSVP to the event" do
      member = create(:user)
      rsvp = EventRsvp.create!(event: event, user: member, status: EventRsvp::MAYBE)

      expect(event.rsvp_for(member)).to eq(rsvp)
    end

    it "is nil for a member without an RSVP or for a visitor" do
      expect(event.rsvp_for(create(:user))).to be_nil
      expect(event.rsvp_for(nil)).to be_nil
    end
  end

  describe "Event#shows_rsvp_buttons_to?" do
    let(:host) { event.user }

    it "shows them to guests and visitors of an upcoming event, not to its host" do
      expect(event.shows_rsvp_buttons_to?(create(:user))).to be(true)
      expect(event.shows_rsvp_buttons_to?(nil)).to be(true)
      expect(event.shows_rsvp_buttons_to?(host)).to be(false)
    end

    it "keeps them for a canceled event and drops them once an event has started" do
      event.cancel!
      started = build(:event, starts_at: 1.hour.ago).tap { |e| e.save!(validate: false) }

      expect(event.shows_rsvp_buttons_to?(nil)).to be(true)
      expect(started.shows_rsvp_buttons_to?(nil)).to be(false)
    end
  end

  describe "Event#rsvp_counts" do
    it "counts Going and Maybe responses and leaves out Can't Go" do
      [ EventRsvp::GOING, EventRsvp::GOING, EventRsvp::MAYBE, EventRsvp::NOT_GOING ].each do |status|
        EventRsvp.create!(event: event, user: create(:user), status: status)
      end

      expect(event.rsvp_counts).to eq(going: 2, maybe: 1)
    end
  end
end
