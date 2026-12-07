require "rails_helper"

RSpec.describe "UserInterest", type: :model do
  let(:user) { User.create!(name: "Jacob Elordi", email: "jacob@example.test") }
  let(:interest) { Interest.create!(name: "Tech") }

  it "links a user to an interest" do
    link = UserInterest.create!(user: user, interest: interest)

    expect(link.reload).to have_attributes(user: user, interest: interest)
  end

  it "needs both a user and an interest" do
    link = UserInterest.new

    expect(link).not_to be_valid
    expect(link.errors[:user]).to include("must exist")
    expect(link.errors[:interest]).to include("must exist")
  end

  it "does not link the same interest to a user twice" do
    UserInterest.create!(user: user, interest: interest)
    duplicate = UserInterest.new(user: user, interest: interest)

    expect(duplicate).not_to be_valid
    expect(duplicate.errors[:interest_id]).to include("has already been taken")
  end

  it "lets two users share the same interest" do
    other_user = User.create!(name: "Priya Shah", email: "priya@example.test")
    UserInterest.create!(user: user, interest: interest)

    expect(UserInterest.new(user: other_user, interest: interest)).to be_valid
  end
end
