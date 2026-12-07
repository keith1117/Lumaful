require "rails_helper"

RSpec.describe Event, "graphic", type: :model do
  it { is_expected.to have_one_attached(:graphic) }

  it "keeps an attached image" do
    event = create(:event)

    event.graphic.attach(io: file_fixture("cover.png").open, filename: "cover.png", content_type: "image/png")

    expect(event.reload.graphic).to be_attached
  end

  describe "validation" do
    let(:event) { build(:event) }

    def attach(bytes, filename:, content_type:)
      event.graphic.attach(io: StringIO.new(bytes), filename: filename, content_type: content_type)
    end

    it "accepts a small PNG" do
      attach(file_fixture("cover.png").binread, filename: "cover.png", content_type: "image/png")

      expect(event).to be_valid
    end

    it "rejects a file that is not a JPEG or PNG" do
      attach("%PDF-1.4\n%%EOF\n", filename: "flyer.pdf", content_type: "application/pdf")

      expect(event).not_to be_valid
      expect(event.errors.full_messages).to include("Graphic must be a JPEG or PNG image")
    end

    it "rejects an image larger than 5 MB" do
      attach(file_fixture("cover.jpg").binread + ("\0" * 5.megabytes),
             filename: "huge_cover.jpg", content_type: "image/jpeg")

      expect(event).not_to be_valid
      expect(event.errors.full_messages).to include("Graphic must be smaller than 5 MB")
    end
  end
end
