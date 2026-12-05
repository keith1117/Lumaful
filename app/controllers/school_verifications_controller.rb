class SchoolVerificationsController < ApplicationController
  before_action :authenticate_user!

  def new
    @verification_request = SchoolVerificationRequest.new
  end

  def create
    email = if request.format.json?
      params.permit(:email)[:email]
    else
      params.expect(school_verification: [ :email ])[:email]
    end
    options = Rails.configuration.x.school_verification
    @verification_request = current_user.school_verification_requests.build(
      email: email, expires_at: Time.current + options.link_duration)
    unless @verification_request.valid?
      return verification_error(@verification_request.errors.full_messages.to_sentence, :unprocessable_content)
    end

    issued = current_user.with_lock do
      now = Time.current
      recent = current_user.school_verification_requests.where(created_at: (now - options.request_window)..now)
      next false if recent.count >= options.request_limit

      current_user.school_verification_requests.pending.update_all(replaced_at: now)
      @verification_request.save!
    end
    return verification_error("Verification request limit reached. Please try again later.", :too_many_requests) unless issued

    SchoolVerificationMailer.with(verification_request: @verification_request).verification_link.deliver_later
    verification_success("Verification email sent.", :accepted)
  end

  def confirmation
    no_store
    response.set_header("Referrer-Policy", "no-referrer")
    @token = params.permit(:token)[:token]
    @verification_request = SchoolVerificationRequest.find_usable_for(current_user, @token)
    invalid_link unless @verification_request
  end

  def confirm
    token = params.permit(:token)[:token]
    confirmed = current_user.with_lock do
      verification_request = SchoolVerificationRequest.find_usable_for(current_user, token)
      next false unless verification_request

      now = Time.current
      school = School.find_or_create_by!(name: verification_request.school_name)
      current_user.update!(verified_school: school, verified_school_email: verification_request.email, school_verified_at: now)
      verification_request.update!(used_at: now)
      true
    end
    return invalid_link unless confirmed

    verification_success("School email verified.", :ok)
  end

  private

  def invalid_link
    @verification_request = SchoolVerificationRequest.new
    verification_error("This verification link is invalid. You can request a new verification link.", :unprocessable_content)
  end

  def verification_success(message, status)
    respond_to do |format|
      format.html { redirect_to new_school_verification_path, notice: message, status: :see_other }
      format.json { render json: { message: message }, status: status }
    end
  end

  def verification_error(message, status)
    respond_to do |format|
      format.html do
        flash.now[:alert] = message
        render :new, status: status
      end
      format.json { render json: { error: message }, status: status }
    end
  end
end
