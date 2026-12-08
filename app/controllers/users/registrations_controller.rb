module Users
  class RegistrationsController < Devise::RegistrationsController
    before_action :permit_name, only: :create

    private

    def permit_name
      devise_parameter_sanitizer.permit(:sign_up, keys: [ :name ])
    end
  end
end
