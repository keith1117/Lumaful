# Supply the current member in tests while the shared login page is being built.
module CommunityBddIdentity
  HEADER = "X-Community-Bdd-Account".freeze

  def current_user
    account_id = request.headers[HEADER]
    return User.find(account_id) if account_id.present?

    super if defined?(super)
  end
end

if Rails.env.test?
  ApplicationController.prepend(CommunityBddIdentity)
  ApplicationController.helper_method(:current_user)
end
