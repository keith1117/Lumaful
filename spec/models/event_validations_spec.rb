require "rails_helper"

RSpec.describe Event, "validations", type: :model do
  subject(:event) { build(:event) }

  it "is valid with the factory's details" do
    expect(event).to be_valid
  end

  it { is_expected.to validate_presence_of(:title) }
end
