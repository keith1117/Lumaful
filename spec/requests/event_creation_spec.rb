require "rails_helper"

RSpec.describe "Creating events", type: :request do
  let(:host) { create(:user) }

  def event_params(**overrides)
    { title: "Board Game Night", starts_at: 3.days.from_now, location: "70 Washington Square S, New York, NY",
      visibility: "public" }.merge(overrides)
  end

  describe "GET /events/new" do
    it "sends a visitor to sign in" do
      get new_event_path

      expect(response).to redirect_to(new_user_session_path)
    end

    it "asks a signed-in user for visibility as a choice, not for a host" do
      sign_in host

      get new_event_path

      form = response.parsed_body
      expect(form.css("select#event_visibility option").map(&:text)).to eq([ "Public", "Private", "School only" ])
      expect(form.at_css("#event_user_id")).to be_nil
    end
  end

  describe "POST /events" do
    context "when signed in" do
      before { sign_in host }

      it "creates the event with the signed-in user as its host" do
        expect { post events_path, params: { event: event_params } }.to change(Event, :count).by(1)

        event = Event.last
        expect(event.user).to eq(host)
        expect(response).to redirect_to(event_path(event))
        follow_redirect!
        expect(response.parsed_body.text).to include("Event was successfully created.")
      end

      it "re-renders the form with an error when the title is blank" do
        expect { post events_path, params: { event: event_params(title: "") } }.not_to change(Event, :count)

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.parsed_body.text).to include("Title can't be blank")
      end

      it "rejects a start time in the past" do
        expect { post events_path, params: { event: event_params(starts_at: 1.day.ago) } }.not_to change(Event, :count)

        expect(response.parsed_body.text).to include("Start time must be in the future")
      end

      it "ignores a host chosen in the form" do
        someone_else = create(:user)

        post events_path, params: { event: event_params(user_id: someone_else.id) }

        expect(Event.last.user).to eq(host)
      end
    end

    context "when not signed in" do
      it "creates nothing and sends the visitor to sign in" do
        expect { post events_path, params: { event: event_params(user_id: host.id) } }.not_to change(Event, :count)

        expect(response).to redirect_to(new_user_session_path)
      end
    end
  end
end
