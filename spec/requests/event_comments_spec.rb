require "rails_helper"

RSpec.describe "Event activity comments", type: :request do
  let(:password) { "CampusExample123!" }
  let(:attendee) { User.create!(name: "Avery Attendee", email: "avery@example.test", password: password) }
  let(:host) { User.create!(name: "Morgan Host", email: "morgan@example.test") }
  let(:event) { host.events.create!(title: "Club Showcase", visibility: Event::PUBLIC_VISIBILITY) }

  it "records a comment under the event as the signed-in attendee" do
    event.event_rsvps.create!(user: attendee, status: EventRsvp::GOING)
    log_in(attendee)

    expect do
      post event_event_posts_path(event), params: { event_post: { body: "Can I bring a guest?" } }
    end.to change { event.event_posts.count }.by(1)

    expect(event.event_posts.sole).to have_attributes(user: attendee, activity_kind: "comment")
    expect(response).to redirect_to(event_path(event, anchor: "event-activity-stream"))
  end

  it "requires a signed-in attendee or host to post a comment" do
    expect do
      post event_event_posts_path(event), params: { event_post: { body: "Can I bring a guest?" } }
    end.not_to change(EventPost, :count)
    expect(response).to redirect_to(new_user_session_path)

    log_in(attendee)
    expect do
      post event_event_posts_path(event), params: { event_post: { body: "Can I bring a guest?" } }
    end.not_to change(EventPost, :count)
    expect(response).to have_http_status(:forbidden)
  end

  def log_in(user)
    post user_session_path, params: { user: { email: user.email, password: password } }
    expect(response).to have_http_status(:redirect)
  end
end
