require "rails_helper"

# Model specs for User Interests (docs/user_interests.md).
RSpec.describe "Interest", type: :model do
  describe "validations" do
    it "accepts a name up to 30 characters" do
      expect(Interest.new(name: "a" * 30)).to be_valid
    end

    it "needs a name" do
      interest = Interest.new(name: "   ")

      expect(interest).not_to be_valid
      expect(interest.errors[:name]).to include("can't be blank")
    end

    it "rejects a name longer than 30 characters" do
      interest = Interest.new(name: "Competitive underwater basket weaving club")

      expect(interest).not_to be_valid
      expect(interest.errors[:name]).to include("is too long (maximum is 30 characters)")
    end

    it "does not allow the same name twice, ignoring case" do
      Interest.create!(name: "Tech")
      duplicate = Interest.new(name: "tech")

      expect(duplicate).not_to be_valid
      expect(duplicate.errors[:name]).to include("has already been taken")
    end
  end

  it "trims extra spaces from the name before saving" do
    expect(Interest.create!(name: "  board   games ").name).to eq("board games")
  end

  it "has the five preset interests" do
    expect(Interest::PRESETS).to eq(%w[Tech Music Sports Art Business])
  end

  describe ".for" do
    it "reuses an existing interest, ignoring case and extra spaces" do
      tech = Interest.create!(name: "Tech")

      expect(Interest.for("  tech ")).to eq(tech)
    end

    it "uses the preset's spelling when a preset is typed in another case" do
      expect(Interest.for(" tech ").name).to eq("Tech")
    end

    it "builds a new unsaved interest when none match" do
      interest = Interest.for(" Chess ")

      expect(interest).to be_new_record
      expect(interest.name).to eq("Chess")
    end
  end

  describe "associations" do
    it "removes its links to users when it is deleted" do
      user = User.create!(name: "Jacob Elordi", email: "jacob@example.test")
      interest = Interest.create!(name: "Tech")
      UserInterest.create!(user: user, interest: interest)

      expect { interest.destroy }.to change(UserInterest, :count).by(-1)
      expect(user.reload).to be_persisted
    end
  end
end
