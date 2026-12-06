require "rails_helper"

RSpec.describe Event, "validations", type: :model do
  include ActiveSupport::Testing::TimeHelpers

  subject(:event) { build(:event) }

  it "is valid with the factory's details" do
    expect(event).to be_valid
  end

  it { is_expected.to validate_presence_of(:title) }

  describe "start time" do
    it "must be in the future for a new event" do
      event.starts_at = 1.minute.ago

      expect(event).not_to be_valid
      expect(event.errors.full_messages).to include("Start time must be in the future")
    end

    it "may be left blank" do
      event.starts_at = nil

      expect(event).to be_valid
    end

    it "is not rechecked when an existing event is updated as time passes" do
      event.save!

      travel_to(4.days.from_now) { expect(event.update(title: "Renamed")).to be(true) }
    end
  end
end
