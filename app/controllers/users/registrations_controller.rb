module Users
  class RegistrationsController < Devise::RegistrationsController
    before_action :permit_name, only: :create

    private

    # The model skips the confirmation check when the field is missing
    # (other code creates users without one), but sign-up always needs it.
    def sign_up_params
      super.with_defaults(password_confirmation: "")
    end

    def permit_name
      devise_parameter_sanitizer.permit(:sign_up, keys: [ :name ])
    end
  end
end
