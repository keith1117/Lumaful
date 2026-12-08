require "rails_helper"

RSpec.describe "Attendee matching", type: :request do
  let(:password) { "CampusExample123!" }
  let(:host) { User.create!(name: "Event Host", email: "host@example.test", password: password) }
  let(:event) do
    Event.create!(user: host, title: "Robotics Hackathon", starts_at: 3.days.from_now,
                  visibility: Event::PUBLIC_VISIBILITY)
  end
  let(:jacob) { student("Jacob Elordi", %w[Tech]) }
  let(:priya) { student("Priya Shah", %w[Tech]) }

  def student(name, interests)
    user = User.create!(name: name, email: "#{name.parameterize}@example.test", password: password)
    user.replace_interests!(interests)
    user
  end

  def rsvp(user, status: EventRsvp::GOING, open_to_buddies: false)
    EventRsvp.create!(event: event, user: user, status: status, open_to_buddies: open_to_buddies)
  end

  def log_in(account)
    post user_session_path, params: { user: { email: account.email, password: password } }
  end

  def page_html
    Nokogiri::HTML(response.body)
  end

  describe "the Buddy Check panel on GET /events/:id" do
    it "offers Find a buddy to a Going attendee" do
      rsvp(jacob)
      log_in(jacob)

      get event_path(event)

      expect(page_html.css("#buddy-check").text).to include("Find a buddy")
    end

    it "offers Leave buddy matching once I've joined" do
      rsvp(jacob, open_to_buddies: true)
      log_in(jacob)

      get event_path(event)

      expect(page_html.css("#buddy-check").text).to include("Leave buddy matching")
      expect(page_html.css("#buddy-check").text).not_to include("Find a buddy")
    end

    it "tells a Maybe attendee to RSVP as Going instead" do
      rsvp(jacob, status: EventRsvp.response_status("maybe"))
      log_in(jacob)

      get event_path(event)

      expect(page_html.css("#buddy-check").text).to include("RSVP as Going to find a buddy.")
      expect(page_html.css("#buddy-check").text).not_to include("Find a buddy")
    end
  end

  describe "POST /events/:event_id/buddy_matching" do
    it "lets a Going attendee join" do
      rsvp(jacob)
      log_in(jacob)

      post event_buddy_matching_path(event)

      expect(response).to redirect_to(event_path(event))
      follow_redirect!
      expect(response.body).to include("You&#39;re open to meeting other attendees.")
      expect(jacob.event_rsvps.find_by(event: event).open_to_buddies).to be(true)
    end

    it "does not let a Maybe attendee join" do
      maybe = rsvp(jacob, status: EventRsvp.response_status("maybe"))
      log_in(jacob)

      post event_buddy_matching_path(event)

      expect(response).to redirect_to(event_path(event))
      follow_redirect!
      expect(response.body).to include("RSVP as Going to find a buddy.")
      expect(maybe.reload.open_to_buddies).to be(false)
    end

    it "sends a visitor to sign in" do
      post event_buddy_matching_path(event)

      expect(response).to redirect_to(new_user_session_path)
    end

    it "blocks an event the student isn't allowed to see" do
      private_event = Event.create!(user: host, title: "Founders Dinner", starts_at: 3.days.from_now,
                                    visibility: Event::PRIVATE_VISIBILITY)
      log_in(jacob)

      post event_buddy_matching_path(private_event)

      expect(response).to have_http_status(:forbidden)
    end
  end

  describe "DELETE /events/:event_id/buddy_matching" do
    it "lets me leave buddy matching" do
      going = rsvp(jacob, open_to_buddies: true)
      log_in(jacob)

      delete event_buddy_matching_path(event)

      expect(response).to redirect_to(event_path(event))
      follow_redirect!
      expect(response.body).to include("You left buddy matching.")
      expect(going.reload.open_to_buddies).to be(false)
    end
  end

  describe "GET /events/:event_id/buddies" do
    it "lists my matches with what we share and a request button" do
      rsvp(jacob, open_to_buddies: true)
      rsvp(priya, open_to_buddies: true)
      log_in(jacob)

      get event_buddies_path(event)

      match = page_html.at_css("#buddy-matches li")
      expect(match.text).to include("Priya Shah", "1 shared interest: Tech")
      expect(match.css("button, input[type=submit]").map { |button| button.text.presence || button["value"] })
        .to include("Send buddy request")
    end

    it "asks me to join first and shows nobody" do
      rsvp(jacob)
      rsvp(priya, open_to_buddies: true)
      log_in(jacob)

      get event_buddies_path(event)

      expect(response.body).to include("Join buddy matching to see who else is looking for a buddy.")
      expect(response.body).not_to include("Priya Shah")
    end

    it "says so when nobody shares my interests" do
      rsvp(jacob, open_to_buddies: true)
      rsvp(student("Sam Lee", %w[Sports]), open_to_buddies: true)
      log_in(jacob)

      get event_buddies_path(event)

      expect(response.body).to include("No buddies match your interests yet. Check back closer to the event.")
      expect(response.body).not_to include("Sam Lee")
    end

    it "shows Request pending instead of the button after I've sent one" do
      rsvp(jacob, open_to_buddies: true)
      rsvp(priya, open_to_buddies: true)
      BuddyRequest.create!(event: event, sender: jacob, receiver: priya)
      log_in(jacob)

      get event_buddies_path(event)

      match = page_html.at_css("#buddy-matches li")
      expect(match.text).to include("Request pending")
      expect(match.css("button, input[type=submit]")).to be_empty
    end

    it "lists accepted requests under my buddies" do
      rsvp(jacob, open_to_buddies: true)
      rsvp(priya, open_to_buddies: true)
      BuddyRequest.create!(event: event, sender: jacob, receiver: priya, status: "accepted")
      log_in(jacob)

      get event_buddies_path(event)

      expect(page_html.css("#my-buddies").text).to include("Priya Shah")
    end

    it "sends a visitor to sign in" do
      get event_buddies_path(event)

      expect(response).to redirect_to(new_user_session_path)
    end
  end

  describe "POST /events/:event_id/buddy_requests" do
    it "sends a buddy request to a match" do
      rsvp(jacob, open_to_buddies: true)
      rsvp(priya, open_to_buddies: true)
      log_in(jacob)

      expect do
        post event_buddy_requests_path(event), params: { receiver_id: priya.id }
      end.to change(BuddyRequest.pending.where(sender: jacob, receiver: priya), :count).by(1)

      expect(response).to redirect_to(event_buddies_path(event))
      follow_redirect!
      expect(response.body).to include("Buddy request sent to Priya Shah.")
    end

    it "does not send a second request to the same person" do
      rsvp(jacob, open_to_buddies: true)
      rsvp(priya, open_to_buddies: true)
      BuddyRequest.create!(event: event, sender: jacob, receiver: priya)
      log_in(jacob)

      expect do
        post event_buddy_requests_path(event), params: { receiver_id: priya.id }
      end.not_to change(BuddyRequest, :count)

      follow_redirect!
      expect(response.body).to include("You can&#39;t send a buddy request to Priya Shah.")
    end

    it "shows the same message instead of an error when both people send at the same moment" do
      rsvp(jacob, open_to_buddies: true)
      rsvp(priya, open_to_buddies: true)
      BuddyRequest.create!(event: event, sender: priya, receiver: jacob)
      # Pretend Priya's request landed right after Jacob's validation ran.
      allow_any_instance_of(BuddyRequest).to receive(:no_request_between_us_yet)
      log_in(jacob)

      expect do
        post event_buddy_requests_path(event), params: { receiver_id: priya.id }
      end.not_to change(BuddyRequest, :count)

      expect(response).to redirect_to(event_buddies_path(event))
      follow_redirect!
      expect(response.body).to include("You can&#39;t send a buddy request to Priya Shah.")
    end

    it "does not send a request to someone who isn't in buddy matching" do
      rsvp(jacob, open_to_buddies: true)
      rsvp(priya)
      log_in(jacob)

      expect do
        post event_buddy_requests_path(event), params: { receiver_id: priya.id }
      end.not_to change(BuddyRequest, :count)
    end

    it "sends a visitor to sign in without creating anything" do
      post event_buddy_requests_path(event), params: { receiver_id: priya.id }

      expect(response).to redirect_to(new_user_session_path)
      expect(BuddyRequest.count).to eq(0)
    end
  end

  describe "PATCH /events/:event_id/buddy_requests/:id" do
    let(:sam) { student("Sam Lee", %w[Tech]) }
    let(:buddy_request) do
      rsvp(jacob, open_to_buddies: true)
      rsvp(priya, open_to_buddies: true)
      BuddyRequest.create!(event: event, sender: jacob, receiver: priya)
    end

    it "shows requests sent to me with Accept and Decline buttons" do
      buddy_request
      log_in(priya)

      get event_buddies_path(event)

      incoming = page_html.at_css("#buddy-requests li")
      expect(incoming.text).to include("Jacob Elordi")
      expect(incoming.css("button").map(&:text)).to contain_exactly("Accept", "Decline")
    end

    it "lets the receiver accept, and the sender shows under my buddies" do
      log_in(priya)

      patch event_buddy_request_path(event, buddy_request), params: { status: "accepted" }

      expect(buddy_request.reload).to be_accepted
      expect(response).to redirect_to(event_buddies_path(event))
      follow_redirect!
      expect(response.body).to include("You and Jacob Elordi are now buddies.")
      expect(page_html.css("#my-buddies").text).to include("Jacob Elordi")
    end

    it "lets the receiver decline" do
      log_in(priya)

      patch event_buddy_request_path(event, buddy_request), params: { status: "declined" }

      expect(buddy_request.reload).to be_declined
      follow_redirect!
      expect(response.body).to include("Buddy request from Jacob Elordi declined.")
      expect(page_html.css("#my-buddies").text).not_to include("Jacob Elordi")
    end

    it "does not let the sender accept their own request" do
      log_in(jacob)

      patch event_buddy_request_path(event, buddy_request), params: { status: "accepted" }

      expect(response).to have_http_status(:forbidden)
      expect(buddy_request.reload).to be_pending
    end

    it "does not let another student change the request" do
      log_in(sam)

      patch event_buddy_request_path(event, buddy_request), params: { status: "declined" }

      expect(response).to have_http_status(:forbidden)
      expect(buddy_request.reload).to be_pending
    end

    it "ignores a status that isn't accept or decline" do
      log_in(priya)

      patch event_buddy_request_path(event, buddy_request), params: { status: "nonsense" }

      expect(buddy_request.reload).to be_pending
      follow_redirect!
      expect(response.body).to include("That buddy request can&#39;t be changed.")
    end

    it "sends a visitor to sign in without changing anything" do
      patch event_buddy_request_path(event, buddy_request), params: { status: "accepted" }

      expect(response).to redirect_to(new_user_session_path)
      expect(buddy_request.reload).to be_pending
    end
  end
end
