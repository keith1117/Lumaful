require "rails_helper"

RSpec.describe "Editing events", type: :request do
  let(:host) { create(:user) }
  let(:event) { create(:event, user: host, title: "Board Game Night") }

  before { sign_in host }

  describe "PATCH /events/:id" do
    it "saves the host's changes" do
      patch event_path(event), params: { event: { title: "Board Game Marathon" } }

      expect(response).to redirect_to(event_path(event))
      expect(event.reload.title).to eq("Board Game Marathon")
    end

    it "keeps the saved event unchanged when the title is cleared" do
      patch event_path(event), params: { event: { title: "" } }

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body.text).to include("Title can't be blank")
      expect(event.reload.title).to eq("Board Game Night")
    end
  end
end
