require "rails_helper"

RSpec.describe Plan do
  subject { Plan.new(name: "Free") }

  it { is_expected.to validate_presence_of(:name) }
  it { is_expected.to validate_uniqueness_of(:name).case_insensitive }
  it { is_expected.to have_many(:users).dependent(:restrict_with_exception) }

  describe ".free" do
    it "creates the Free plan the first time it is needed" do
      expect { Plan.free }.to change(Plan, :count).by(1)
      expect(Plan.free.name).to eq("Free")
    end

    it "reuses the Free plan after that" do
      first = Plan.free
      expect(Plan.free).to eq(first)
      expect(Plan.where(name: "Free").count).to eq(1)
    end
  end
end
