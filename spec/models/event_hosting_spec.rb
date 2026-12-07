require "rails_helper"

RSpec.describe Event, "hosting", type: :model do
  include ActiveSupport::Testing::TimeHelpers

  let(:host) { create(:user) }
  let(:event) { create(:event, user: host) }

  describe "#hosted_by?" do
    it "is true for the user who created the event" do
      expect(event.hosted_by?(host)).to be(true)
    end

    it "is false for any other user" do
      expect(event.hosted_by?(create(:user))).to be(false)
    end

    it "is false for a visitor" do
      expect(event.hosted_by?(nil)).to be(false)
    end
  end

  describe "#ended?" do
    def event_with(starts_at:, ends_at: nil)
      build(:event, starts_at: starts_at, ends_at: ends_at)
    end

    it "is true once the end time has passed" do
      expect(event_with(starts_at: 3.hours.ago, ends_at: 1.hour.ago)).to be_ended
    end

    it "is false while the event is still running" do
      expect(event_with(starts_at: 1.hour.ago, ends_at: 1.hour.from_now)).not_to be_ended
    end

    it "uses the start time when there is no end time" do
      expect(event_with(starts_at: 1.hour.ago)).to be_ended
      expect(event_with(starts_at: 1.hour.from_now)).not_to be_ended
    end

    it "is false for an event without any times" do
      expect(event_with(starts_at: nil)).not_to be_ended
    end
  end

  describe "#editable_by?" do
    it "lets the host edit an event that hasn't ended" do
      expect(event.editable_by?(host)).to be(true)
    end

    it "does not let the host edit an event that has ended" do
      event.update_columns(starts_at: 3.hours.ago, ends_at: 1.hour.ago)

      expect(event.editable_by?(host)).to be(false)
    end

    it "does not let anyone else edit the event" do
      expect(event.editable_by?(create(:user))).to be(false)
    end

    it "does not let the host edit an event they canceled" do
      event.cancel!

      expect(event.editable_by?(host)).to be(false)
    end
  end

  describe "#cancel!" do
    it "marks the event canceled and records when" do
      freeze_time do
        event.cancel!

        expect(event.reload).to be_canceled
        expect(event.canceled_at).to eq(Time.current)
      end
    end

    it "keeps the event and its RSVPs instead of deleting them" do
      EventRsvp.create!(event: event, user: create(:user), status: 0)

      event.cancel!

      expect(Event.exists?(event.id)).to be(true)
      expect(event.event_rsvps.count).to eq(1)
    end
  end

  describe "#cancelable_by?" do
    it "is true for the host of a published event" do
      expect(event.cancelable_by?(host)).to be(true)
    end

    it "is false for anyone else" do
      expect(event.cancelable_by?(create(:user))).to be(false)
      expect(event.cancelable_by?(nil)).to be(false)
    end

    it "is false once the event is canceled" do
      event.cancel!

      expect(event.cancelable_by?(host)).to be(false)
    end
  end
end
