require "rails_helper"

RSpec.describe "User registration" do
  let(:valid_params) do
    { name: "Casey Doe", email: "casey@campus.test",
      password: "CampusPass123!", password_confirmation: "CampusPass123!" }
  end

  def sign_up(**overrides)
    post user_registration_path, params: { user: valid_params.merge(overrides) }
  end

  describe "GET /users/sign_up" do
    it "shows a form for name, email, password, and confirmation" do
      get new_user_registration_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Name", "Email", "Password", "Password confirmation")
      expect(response.body).to include('value="Sign up"')
      expect(response.body).to include("8 characters minimum")
    end
  end

  describe "POST /users" do
    context "with valid details" do
      it "creates one account and signs the new user in" do
        expect { sign_up }.to change(User, :count).by(1)

        expect(response).to redirect_to(root_path)
        follow_redirect!
        expect(response.body).to include("Welcome! You have signed up successfully.")
        expect(controller.current_user.email).to eq("casey@campus.test")
      end

      it "saves the name" do
        sign_up
        expect(User.last.name).to eq("Casey Doe")
      end
    end

    context "with missing or invalid details" do
      it "creates no account and shows what is wrong" do
        expect { sign_up(name: "", email: "casey@") }.not_to change(User, :count)

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include("Name can&#39;t be blank", "Email is invalid")
      end

      it "keeps the name and email that were typed" do
        sign_up(email: "casey@")

        expect(response.body).to include('value="Casey Doe"', 'value="casey@"')
      end

      it "creates no account when the confirmation field is left out of the request" do
        params = { user: valid_params.except(:password_confirmation) }

        expect { post user_registration_path, params: params }.not_to change(User, :count)
        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include("Password confirmation can&#39;t be blank")
      end

      it "creates no account when the confirmation is sent as null" do
        params = { user: valid_params.merge(password_confirmation: nil) }

        expect { post user_registration_path, params: params, as: :json }.not_to change(User, :count)
      end

      it "does not refill the password fields" do
        sign_up(password_confirmation: "Different123!")

        expect(response.body).not_to include("CampusPass123!", "Different123!")
      end
    end

    context "when the email is already registered" do
      before { User.create!(valid_params) }

      it "rejects the same email in different capitals" do
        expect { sign_up(email: "CASEY@CAMPUS.TEST") }.not_to change(User, :count)
        expect(response.body).to include("Email has already been taken")
      end
    end

    context "when another sign-up takes the same email at the same moment" do
      it "shows the usual taken message instead of an error page" do
        # Both requests pass the uniqueness check before either one saves.
        allow_any_instance_of(ActiveRecord::Validations::UniquenessValidator).to receive(:validate_each)
        User.create!(valid_params)

        expect { sign_up(name: "Other Casey") }.not_to change(User, :count)
        expect(response).to have_http_status(:unprocessable_content)
        expect(response.body).to include("Email has already been taken")
        expect(response.body).to include('value="Other Casey"')
      end
    end

    context "when the request tries to pick a role or plan" do
      it "ignores them and gives the standard User role on the Free plan" do
        premium = Plan.create!(name: "Premium")

        sign_up(role: "admin", plan_id: premium.id)

        user = User.find_by!(email: "casey@campus.test")
        expect(user.role).to eq("user")
        expect(user.plan).to eq(Plan.free)
      end
    end

    context "with a school email" do
      it "does not mark the school as verified" do
        sign_up

        user = User.find_by!(email: "casey@campus.test")
        expect(user.school_verified_at).to be_nil
        expect(user).not_to be_school_verified
      end
    end
  end
end
