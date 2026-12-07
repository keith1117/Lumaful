class InterestsController < ApplicationController
  before_action :authenticate_user!
  before_action :reject_other_users, only: :update

  # GET /profile/interests
  def edit
    load_interest_names
  end

  # PATCH /profile/interests
  def update
    current_user.replace_interests!(picked_names)
    redirect_to edit_interests_path, notice: "Your interests were saved."
  rescue ActiveRecord::RecordInvalid => error
    @error = error_message_for(error.record)
    load_interest_names
    render :edit, status: :unprocessable_content
  end

  private
    def load_interest_names
      @interest_names = current_user.interests.pluck(:name)
    end

    # The ticked presets plus whatever was typed in "Add your own interest".
    def picked_names
      Array(params[:interest_names]).map(&:to_s) + [ params[:custom_interest].to_s ]
    end

    # An invalid Interest can only mean the custom one was too long, a User
    # error is the 10 interest limit.
    def error_message_for(record)
      return "Each interest must be 30 characters or fewer." if record.is_a?(Interest)

      record.errors.full_messages.to_sentence
    end

    # This page only edits the signed-in student, so a user_id for anyone else
    # means someone is trying to change another student's interests.
    def reject_other_users
      return if params[:user_id].blank? || params[:user_id].to_s == current_user.id.to_s

      redirect_to edit_interests_path, alert: "You can only edit your own interests."
    end
end
