module Users
  class RegistrationsController < Devise::RegistrationsController
    before_action :permit_name, only: :create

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
