require "rails_helper"

RSpec.describe "Editing events", type: :request do
  let(:host) { create(:user) }
  let(:other_user) { create(:user) }
  let(:event) { create(:event, user: host, title: "Board Game Night") }
  let(:not_authorized) { "You are not authorized to manage this event." }

  def edit_link
    response.parsed_body.at_css("a[href='#{edit_event_path(event)}']")
  end

  context "as the host" do
    before { sign_in host }

    it "shows an edit link on the event page" do
      get event_path(event)

      expect(edit_link).to be_present
    end

    it "saves the host's changes" do
      patch event_path(event), params: { event: { title: "Board Game Marathon", visibility: "private" } }

      expect(response).to redirect_to(event_path(event))
      expect(event.reload).to have_attributes(title: "Board Game Marathon", visibility: "private")
    end

    it "keeps the saved event unchanged when the title is cleared" do
      patch event_path(event), params: { event: { title: "" } }

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body.text).to include("Title can't be blank")
      expect(event.reload.title).to eq("Board Game Night")
    end
  end

  context "as the host of an event that has ended" do
    before do
      event.update_columns(starts_at: 3.days.ago, ends_at: 2.days.ago)
      sign_in host
    end

    it "hides the edit link" do
      get event_path(event)

      expect(edit_link).to be_nil
    end

    it "refuses the edit page and changes" do
      get edit_event_path(event)
      expect(response).to redirect_to(events_path)

      patch event_path(event), params: { event: { title: "Rewritten History" } }
      expect(event.reload.title).to eq("Board Game Night")
    end
  end

  context "as the host of an event they canceled" do
    before do
      event.cancel!
      sign_in host
    end

    it "hides the edit link" do
      get event_path(event)

      expect(edit_link).to be_nil
    end

    it "refuses changes without notifying attendees" do
      expect do
        patch event_path(event), params: { event: { title: "Back On" } }
      end.not_to have_enqueued_job

      expect(event.reload.title).to eq("Board Game Night")
    end
  end

  context "as a signed-in user who is not the host" do
    before { sign_in other_user }

    it "hides the edit link" do
      get event_path(event)

      expect(edit_link).to be_nil
    end

    it "is sent back to the events list with a message" do
      get edit_event_path(event)

      expect(response).to redirect_to(events_path)
      follow_redirect!
      expect(response.parsed_body.at_css("[role=alert]").text).to eq(not_authorized)
    end

    it "gets a 403 with the message for a JSON request" do
      get edit_event_path(event, format: :json)

      expect(response).to have_http_status(:forbidden)
      expect(response.parsed_body).to eq("error" => not_authorized)
    end

    it "cannot change the event through JSON" do
      patch event_path(event, format: :json), params: { event: { title: "Hijacked" } }

      expect(response).to have_http_status(:forbidden)
      expect(event.reload.title).to eq("Board Game Night")
    end

    it "cannot change the event" do
      patch event_path(event), params: { event: { title: "Hijacked" } }

      expect(response).to redirect_to(events_path)
      expect(event.reload.title).to eq("Board Game Night")
    end

    it "is refused the same way for a private event" do
      private_event = create(:event, user: host, visibility: :private)

      get edit_event_path(private_event)

      expect(response).to redirect_to(events_path)
    end
  end

  context "as a visitor" do
    it "is sent to sign in and cannot change the event" do
      patch event_path(event), params: { event: { title: "Hijacked" } }

      expect(response).to redirect_to(new_user_session_path)
      expect(event.reload.title).to eq("Board Game Night")
    end
  end
end
