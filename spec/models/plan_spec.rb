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

    it "uses the plan another sign-up just created when both try to create it at once" do
      winner = Plan.create!(name: "Free")
      allow(Plan).to receive(:find_or_create_by!).and_raise(ActiveRecord::RecordNotUnique)

      expect(Plan.free).to eq(winner)
    end

    it "uses the winner when the uniqueness validation catches the race instead" do
      winner = Plan.create!(name: "Free")
      allow(Plan).to receive(:find_or_create_by!).and_raise(ActiveRecord::RecordInvalid.new(Plan.new))

      expect(Plan.free).to eq(winner)
    end

    it "reuses the Free plan after that" do
      first = Plan.free
      expect(Plan.free).to eq(first)
      expect(Plan.where(name: "Free").count).to eq(1)
    end
  end
end

RSpec.describe Plan, "limits" do
  it "lets Free hosts run 2 active events and no Featured events" do
    expect(Plan.free).to have_attributes(max_active_events: 2, featured_events: false)
  end

  it "lets Premium hosts run 5 active events and mark events Featured" do
    expect(Plan.premium).to have_attributes(name: "Premium", max_active_events: 5, featured_events: true)
  end

  it "uses the Premium plan a concurrent request just created" do
    winner = Plan.create!(name: "Premium")
    allow(Plan).to receive(:find_or_create_by!).and_raise(ActiveRecord::RecordNotUnique)

    expect(Plan.premium).to eq(winner)
  end

  it "reuses the Premium plan once it exists" do
    expect(Plan.premium).to eq(Plan.premium)
    expect(Plan.where(name: "Premium").count).to eq(1)
  end

  it "fills in the limits for a plan created by name only" do
    expect(Plan.find_or_create_by!(name: "Premium").max_active_events).to eq(5)
  end
end
