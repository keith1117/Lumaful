require "rails_helper"

RSpec.describe Event, "hosting", type: :model do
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
end
