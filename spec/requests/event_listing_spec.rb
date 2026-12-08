require "rails_helper"

RSpec.describe "Listing events", type: :request do
  let(:host) { create(:user) }

  def sign_out_button
    response.parsed_body.at_css("form[action='#{destroy_user_session_path}'] button")
  end

  before do
    create(:event, user: host, title: "Open Mic", visibility: Event::PUBLIC_VISIBILITY)
    create(:event, user: host, title: "Friends Only Dinner", visibility: Event::PRIVATE_VISIBILITY)
  end

  context "for a visitor" do
    before { get events_path }

    it "lists public events but not private ones" do
      expect(response.parsed_body.text).to include("Open Mic")
      expect(response.parsed_body.text).not_to include("Friends Only Dinner")
    end

    it "offers no sign out button" do
      expect(sign_out_button).to be_nil
    end
  end

  context "for a signed-in host" do
    before do
      sign_in host
      get events_path
    end

    it "lists the host's private events too" do
      expect(response.parsed_body.text).to include("Friends Only Dinner")
    end

    it "offers a sign out button" do
      expect(sign_out_button&.text).to eq("Sign out")
    end
  end

  it "signs the user out" do
    sign_in host

    delete destroy_user_session_path
    get events_path

    expect(response.parsed_body.text).not_to include("Friends Only Dinner")
  end
end
