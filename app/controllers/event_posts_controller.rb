class EventPostsController < ApplicationController
  before_action :authenticate_user!, except: %i[ index show ]
  before_action :set_event_post, only: %i[ show edit update destroy ]
  before_action :require_event_visibility, only: %i[ show edit update destroy ]
  before_action :require_comment_author, only: %i[ edit update destroy ]

  # GET /event_posts or /event_posts.json
  def index
    @event_posts = EventPost.where(event: Event.visible_to(current_user))
  end

  # GET /event_posts/1 or /event_posts/1.json
  def show
  end

  # GET /event_posts/new
  def new
    @event_post = EventPost.new
  end

  # GET /event_posts/1/edit
  def edit
  end

  # POST /events/:event_id/event_posts or /event_posts
  def create
    attributes = params.expect(event_post: [ :event_id, :body ])
    route_event_id = request.path_parameters[:event_id]
    event = Event.find(route_event_id || attributes[:event_id])
    return deny_event_access unless visible_event?(event.id)
    return deny_access("Only the host and attendees with a Going RSVP can comment.") unless event.commentable_by?(current_user)

    @event_post = event.event_posts.build(user: current_user, body: attributes[:body])
    activity_path = event_path(event, anchor: "event-activity-stream") if route_event_id

    respond_to do |format|
      if @event_post.save
        format.html { redirect_to activity_path || @event_post, notice: "Comment posted.", status: :see_other }
        format.json { render :show, status: :created, location: @event_post }
      else
        format.html do
          if activity_path
            redirect_to activity_path, alert: @event_post.errors.full_messages.to_sentence, status: :see_other
          else
            render :new, status: :unprocessable_content
          end
        end
        format.json { render json: @event_post.errors, status: :unprocessable_content }
      end
    end
  end

  # PATCH/PUT /event_posts/1 or /event_posts/1.json
  def update
    respond_to do |format|
      if @event_post.update(event_post_params)
        format.html { redirect_to @event_post, notice: "Event post was successfully updated.", status: :see_other }
        format.json { render :show, status: :ok, location: @event_post }
      else
        format.html { render :edit, status: :unprocessable_content }
        format.json { render json: @event_post.errors, status: :unprocessable_content }
      end
    end
  end

  # DELETE /event_posts/1 or /event_posts/1.json
  def destroy
    @event_post.destroy!

    respond_to do |format|
      format.html { redirect_to event_posts_path, notice: "Event post was successfully destroyed.", status: :see_other }
      format.json { head :no_content }
    end
  end

  private
    # Use callbacks to share common setup or constraints between actions.
    def set_event_post
      @event_post = EventPost.find(params.expect(:id))
    end

    def require_event_visibility
      deny_event_access unless visible_event?(@event_post.event_id)
    end

    def visible_event?(event_id)
      Event.visible_to(current_user).exists?(event_id)
    end

    def require_comment_author
      deny_access("You can only manage your own comments.") unless @event_post.editable_by?(current_user)
    end

    # Only allow a list of trusted parameters through.
    def event_post_params
      params.expect(event_post: [ :body ])
    end
end
