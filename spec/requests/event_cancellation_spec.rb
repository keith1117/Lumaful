require "rails_helper"

RSpec.describe "Canceling events", type: :request do
  let(:host) { create(:user) }
  let(:event) { create(:event, user: host, title: "Board Game Night") }

  def cancel_button
    response.parsed_body.at_css("form[action='#{cancel_event_path(event)}'] button")
  end

  context "as the host" do
    before { sign_in host }

    it "offers a Cancel Event button" do
      get event_path(event)

      expect(cancel_button&.text).to eq("Cancel Event")
    end

    it "cancels the event and shows it as canceled" do
      patch cancel_event_path(event)

      expect(event.reload).to be_canceled
      expect(response).to redirect_to(event_path(event))
      follow_redirect!
      expect(response.parsed_body.text).to include("Event was canceled.", "Canceled")
    end

    it "no longer offers the button once the event is canceled" do
      event.cancel!

      get event_path(event)

      expect(cancel_button).to be_nil
    end

    it "cannot delete the event outright" do
      delete event_path(event)

      expect(response).to have_http_status(:not_found)
      expect(Event.exists?(event.id)).to be(true)
    end
  end

  context "as a signed-in user who is not the host" do
    before { sign_in create(:user) }

    it "hides the Cancel Event button" do
      get event_path(event)

      expect(cancel_button).to be_nil
    end

    it "refuses a direct cancel request" do
      patch cancel_event_path(event)

      expect(response).to have_http_status(:forbidden)
      expect(event.reload).not_to be_canceled
    end
  end

  context "as a visitor" do
    it "is sent to sign in" do
      patch cancel_event_path(event)

      expect(response).to redirect_to(new_user_session_path)
      expect(event.reload).not_to be_canceled
    end
  end
end
