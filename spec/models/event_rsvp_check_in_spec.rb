require "rails_helper"

RSpec.describe EventRsvp, "check-in" do
  include ActiveSupport::Testing::TimeHelpers

  let(:event) { create(:event) }

  def rsvp_for(name: "Alex Kim", email: "alex@campus.test", status: EventRsvp::GOING, admission_state: "confirmed")
    EventRsvp.create!(event: event, user: create(:user, name: name, email: email),
      status: status, admission_state: admission_state)
  end

  describe "#check_in" do
    it "starts out not checked in" do
      expect(rsvp_for).not_to be_checked_in
    end

    it "records the arrival time" do
      rsvp = rsvp_for

      freeze_time do
        expect(rsvp.check_in).to be(true)
        expect(rsvp.reload.checked_in_at).to eq(Time.current)
      end
      expect(rsvp).to be_checked_in
    end

    it "keeps the first arrival time when checked in again" do
      rsvp = rsvp_for
      travel_to(1.hour.ago) { rsvp.check_in }
      first_arrival = rsvp.reload.checked_in_at

      expect(rsvp.check_in).to be(true)
      expect(rsvp.reload.checked_in_at).to eq(first_arrival)
    end

    it "accepts a Going RSVP created before admission states existed" do
      expect(rsvp_for(admission_state: nil).check_in).to be(true)
    end

    {
      "Maybe" => { status: EventRsvp::MAYBE },
      "Can't Go" => { status: EventRsvp::NOT_GOING },
      "waitlisted" => { admission_state: "waitlisted" },
      "pending approval" => { admission_state: "pending" }
    }.each do |label, attributes|
      it "refuses a #{label} RSVP" do
        rsvp = rsvp_for(**attributes)

        expect(rsvp.check_in).to be(false)
        expect(rsvp.errors[:base]).to include("Attendee is not eligible for check-in")
        expect(rsvp.reload.checked_in_at).to be_nil
      end
    end

    it "rechecks eligibility after locking, in case the RSVP changed meanwhile" do
      rsvp = rsvp_for
      EventRsvp.where(id: rsvp.id).update_all(admission_state: "waitlisted")

      expect(rsvp.check_in).to be(false)
      expect(rsvp.errors[:base]).to include("Attendee is not eligible for check-in")
      expect(rsvp.reload.checked_in_at).to be_nil
    end

    it "waits for the event lock that RSVP changes use" do
      rsvp = rsvp_for
      expect(rsvp.event).to receive(:with_lock).and_call_original

      rsvp.check_in
    end

    it "returns false and records nothing when the save fails" do
      rsvp = rsvp_for
      allow(rsvp).to receive(:save).and_return(false)

      expect(rsvp.check_in).to be(false)
      expect(rsvp.reload.checked_in_at).to be_nil
    end
  end

  describe ".checked_in" do
    it "returns only RSVPs with an arrival time" do
      arrived = rsvp_for
      arrived.check_in
      rsvp_for(email: "sam@campus.test")

      expect(EventRsvp.checked_in).to contain_exactly(arrived)
    end
  end

  describe ".matching" do
    let!(:alex) { rsvp_for }
    let!(:alex_two) { rsvp_for(email: "alex.two@campus.test") }
    let!(:sam) { rsvp_for(name: "Sam Lee", email: "sam@campus.test") }

    it "finds a full or partial name, ignoring case" do
      expect(EventRsvp.matching("sam lee")).to contain_exactly(sam)
      expect(EventRsvp.matching("Sa")).to contain_exactly(sam)
    end

    it "finds a full or partial email" do
      expect(EventRsvp.matching("sam@campus.test")).to contain_exactly(sam)
      expect(EventRsvp.matching("sam@")).to contain_exactly(sam)
    end

    it "returns everyone with the same name so the host can tell them apart" do
      expect(EventRsvp.matching("Alex")).to contain_exactly(alex, alex_two)
    end

    it "returns every RSVP for a blank search" do
      expect(EventRsvp.matching("  ")).to contain_exactly(alex, alex_two, sam)
    end

    it "returns nothing when no one matches" do
      expect(EventRsvp.matching("Nobody Here")).to be_empty
    end

    it "treats % and _ as plain characters" do
      expect(EventRsvp.matching("%")).to be_empty
    end
  end
end
