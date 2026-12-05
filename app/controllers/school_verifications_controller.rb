class SchoolVerificationsController < ApplicationController
  before_action :authenticate_user!

  def new
    @verification_request = SchoolVerificationRequest.new
  end

  def create
    email = params.expect(school_verification: [ :email ])[:email]
    @verification_request = current_user.school_verification_requests.build(
      email: email, expires_at: Time.current + Rails.configuration.x.school_verification.link_duration)
    return render :new, status: :unprocessable_content unless @verification_request.valid?

    current_user.with_lock do
      current_user.school_verification_requests.pending.update_all(replaced_at: Time.current)
      @verification_request.save!
    end

    SchoolVerificationMailer.with(verification_request: @verification_request).verification_link.deliver_later
    redirect_to new_school_verification_path, notice: "Verification email sent.", status: :see_other
  end

  def confirmation
    no_store
    response.set_header("Referrer-Policy", "no-referrer")
    @token = params.permit(:token)[:token]
    @verification_request = usable_request(@token)
    invalid_link unless @verification_request
  end

  def confirm
    token = params.permit(:token)[:token]
    confirmed = current_user.with_lock do
      verification_request = usable_request(token)
      next false unless verification_request

      now = Time.current
      school = School.find_or_create_by!(name: verification_request.school_name)
      current_user.update!(verified_school: school, verified_school_email: verification_request.email, school_verified_at: now)
      verification_request.update!(used_at: now)
      true
    end
    return invalid_link unless confirmed

    redirect_to new_school_verification_path, notice: "School email verified.", status: :see_other
  end

  private

  def usable_request(token)
    verification_request = SchoolVerificationRequest.find_signed(token, purpose: SchoolVerificationRequest::TOKEN_PURPOSE)
    verification_request if verification_request&.usable_by?(current_user)
  end

  def invalid_link
    @verification_request = SchoolVerificationRequest.new
    flash.now[:alert] = "This verification link is invalid. You can request a new verification link."
    render :new, status: :unprocessable_content
  end
end
