require "rails_helper"

RSpec.describe "Event graphics", type: :request do
  let(:host) { create(:user) }

  def page_html
    response.parsed_body
  end

  def card_for(event)
    page_html.at_css("##{ActionView::RecordIdentifier.dom_id(event)}")
  end

  describe "creating an event with a graphic" do
    before { sign_in host }

    it "offers a Graphic upload field on the form" do
      get new_event_path

      expect(page_html.at_css("input[type=file][name='event[graphic]']")).to be_present
      expect(page_html.at_css("label[for=event_graphic]")&.text).to eq("Graphic")
    end

    {
      "cover.jpg" => "image/jpeg",
      "cover.png" => "image/png"
    }.each do |file_name, content_type|
      it "attaches a #{content_type} graphic and shows it" do
        post events_path, params: { event: {
          title: "Art Walk", starts_at: 3.days.from_now, location: "Washington Square Park",
          visibility: "public", graphic: fixture_file_upload(file_name, content_type)
        } }

        event = Event.find_by!(title: "Art Walk")
        expect(event.graphic).to be_attached

        follow_redirect!
        expect(page_html.at_css(%(img[src$="/#{file_name}"]))).to be_present

        get events_path
        expect(card_for(event).at_css(%(img[src$="/#{file_name}"]))).to be_present
      end
    end
  end

  describe "uploading a file that is not a JPEG or PNG" do
    before { sign_in host }

    it "does not create the event and explains why" do
      flyer = Rack::Test::UploadedFile.new(StringIO.new("%PDF-1.4\n%%EOF\n"), "application/pdf",
                                           original_filename: "flyer.pdf")

      expect {
        post events_path, params: { event: {
          title: "Art Walk", starts_at: 3.days.from_now, location: "Washington Square Park",
          visibility: "public", graphic: flyer
        } }
      }.not_to change(Event, :count)

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body.text).to include("Graphic must be a JPEG or PNG image")
    end
  end

  describe "an event without a graphic" do
    let(:event) { create(:event, user: host) }

    it "shows the placeholder image on its page" do
      get event_path(event)

      expect(page_html.at_css(%(img[src*="event-placeholder"]))).to be_present
    end

    it "shows the placeholder image on its card in the list" do
      event

      get events_path

      expect(card_for(event).at_css(%(img[src*="event-placeholder"]))).to be_present
    end
  end
end
