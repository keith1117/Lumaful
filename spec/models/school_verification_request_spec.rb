require "rails_helper"

RSpec.describe SchoolVerificationRequest, type: :model do
  include ActiveSupport::Testing::TimeHelpers

  let(:member) { User.create!(name: "UserA", email: "usera@example.test") }
  subject(:verification) do
    described_class.new(user: member, email: "usera@campus.test", expires_at: 20.minutes.from_now)
  end

  it { is_expected.to belong_to(:user) }
  it { is_expected.to validate_presence_of(:expires_at) }

  it "accepts a dotted address with an approved domain in uppercase" do
    verification.email = "user.a+campus@CAMPUS.TEST"

    expect(verification).to be_valid
    expect(verification.school_name).to eq("Example University")
  end

  it "rejects an address at a domain that only resembles an approved domain" do
    verification.email = "usera@campus.test.invalid"

    expect(verification).not_to be_valid
    expect(verification.errors[:email]).to include("must use an approved school domain.")
  end

  it "rejects leading, trailing, and consecutive dots in the local part" do
    aggregate_failures do
      [ ".usera@campus.test", "usera.@campus.test", "user..a@campus.test" ].each do |address|
        verification.email = address
        expect(verification).not_to be_valid
      end
    end
  end

  it "rejects a local part longer than 64 bytes" do
    verification.email = "#{"a" * 65}@campus.test"

    expect(verification).not_to be_valid
  end

  it "looks up a signed link only for its owner and before its expiration" do
    verification.save!
    token = verification.confirmation_token
    other_member = User.create!(name: "UserB", email: "userb@example.test")

    expect(described_class.find_usable_for(member, token)).to eq(verification)
    expect(described_class.find_usable_for(other_member, token)).to be_nil
    travel_to(verification.expires_at + 1.second) do
      expect(described_class.find_usable_for(member, token)).to be_nil
    end
  end
end
