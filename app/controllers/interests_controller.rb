class InterestsController < ApplicationController
  before_action :authenticate_user!
  before_action :reject_other_users, only: :update

  # GET /profile/interests
  def edit
    @interest_names = current_user.interests.map(&:name)
  end

  # PATCH /profile/interests
  def update
    current_user.replace_interests!(picked_names)
    redirect_to edit_interests_path, notice: "Your interests were saved."
  rescue ActiveRecord::RecordInvalid => error
    # An invalid Interest can only mean the custom one was too long, the User
    # error is the 10 interest limit.
    @error = if error.record.is_a?(Interest)
      "Each interest must be 30 characters or fewer."
    else
      error.record.errors.full_messages.to_sentence
    end
    @interest_names = current_user.interests.map(&:name)
    render :edit, status: :unprocessable_content
  end

  private
    # The ticked presets plus whatever was typed in "Add your own interest".
    def picked_names
      Array(params[:interest_names]).map(&:to_s) + [ params[:custom_interest].to_s ]
    end

    # This page only edits the signed-in student, so a user_id for anyone else
    # means someone is trying to change another student's interests.
    def reject_other_users
      return if params[:user_id].blank? || params[:user_id].to_s == current_user.id.to_s

      redirect_to edit_interests_path, alert: "You can only edit your own interests."
    end
end
