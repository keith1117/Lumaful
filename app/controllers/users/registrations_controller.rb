module Users
  class RegistrationsController < Devise::RegistrationsController
    before_action :permit_name, only: :create

    # The unique index catches a second sign-up that passed the uniqueness
    # check at the same moment; show it the same error the check would have.
    def create
      super
    rescue ActiveRecord::RecordNotUnique
      resource.errors.add(:email, :taken)
      clean_up_passwords resource
      render :new, status: :unprocessable_content
    end

    private

    # The model skips the confirmation check when it is nil (other code creates
    # users without one), but sign-up always needs it, missing or null.
    def sign_up_params
      super.tap { |attributes| attributes[:password_confirmation] = attributes[:password_confirmation].to_s }
    end

    def permit_name
      devise_parameter_sanitizer.permit(:sign_up, keys: [ :name ])
    end
  end
end
