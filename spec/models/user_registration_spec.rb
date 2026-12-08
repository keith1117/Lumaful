require "rails_helper"

RSpec.describe User, "registration" do
  def registering(**overrides)
    User.new({ name: "Casey Doe", email: "casey@campus.test",
               password: "CampusPass123!", password_confirmation: "CampusPass123!" }.merge(overrides))
  end

  it "is valid with a name, email, and matching password" do
    expect(registering).to be_valid
  end

  describe "name" do
    it "is required" do
      user = registering(name: "")
      expect(user).not_to be_valid
      expect(user.errors.full_messages).to include("Name can't be blank")
    end
  end

  describe "email" do
    it "is required" do
      user = registering(email: "")
      expect(user).not_to be_valid
      expect(user.errors.full_messages).to include("Email can't be blank")
    end

    it "must look like an email address" do
      user = registering(email: "casey@")
      expect(user).not_to be_valid
      expect(user.errors.full_messages).to include("Email is invalid")
    end

    it "is saved lowercase without surrounding spaces" do
      user = registering(email: "  Casey@CAMPUS.test  ")
      expect(user.email).to eq("casey@campus.test")
    end

    context "when an account already uses it" do
      before { registering.save! }

      it "is taken when typed the same way" do
        user = registering(name: "Another Casey")
        expect(user).not_to be_valid
        expect(user.errors.full_messages).to include("Email has already been taken")
      end

      it "is taken when only the capitalization differs" do
        expect(registering(email: "CASEY@CAMPUS.TEST")).not_to be_valid
      end

      it "is taken when only surrounding spaces differ" do
        expect(registering(email: "  casey@campus.test ")).not_to be_valid
      end
    end
  end

  describe "password" do
    it "is required" do
      user = registering(password: "", password_confirmation: "")
      expect(user).not_to be_valid
      expect(user.errors.full_messages).to include("Password can't be blank")
    end

    it "needs a confirmation" do
      user = registering(password_confirmation: "")
      expect(user).not_to be_valid
      expect(user.errors.full_messages).to include("Password confirmation can't be blank")
    end

    it "must match its confirmation" do
      user = registering(password_confirmation: "Different123!")
      expect(user).not_to be_valid
      expect(user.errors.full_messages).to include("Password confirmation doesn't match Password")
    end

    it "is too short under eight characters" do
      user = registering(password: "Short12", password_confirmation: "Short12")
      expect(user).not_to be_valid
      expect(user.errors.full_messages).to include("Password is too short (minimum is 8 characters)")
    end

    it "is accepted at exactly eight characters" do
      expect(registering(password: "Campus12", password_confirmation: "Campus12")).to be_valid
    end

    it "is stored encrypted, not as typed" do
      user = registering
      user.save!
      expect(user.encrypted_password).to be_present
      expect(user.encrypted_password).not_to eq("CampusPass123!")
      expect(user.valid_password?("CampusPass123!")).to be(true)
    end
  end

  # Seed data and other features' specs create users without passwords.
  # Password rules apply only when a password is being set.
  it "does not require a password from records created without one" do
    expect(User.new(name: "Seeded", email: "seeded@example.test")).to be_valid
  end
end
