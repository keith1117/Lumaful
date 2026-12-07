require "rails_helper"

RSpec.describe Event, type: :model do
  let(:address) { "70 Washington Square S, New York, NY" }

  describe "geocoding the location on save" do
    context "when Mapbox finds the address" do
      before { stub_mapbox_location(address, 40.7295, -73.9972) }

      it "stores the coordinates" do
        event = create(:event, location: address)

        expect(event.latitude).to eq(BigDecimal("40.7295"))
        expect(event.longitude).to eq(BigDecimal("-73.9972"))
        expect(event.geocode_result).to eq(:found)
      end
    end

    context "when Mapbox can't find the address" do
      it "still saves the event, without coordinates" do
        event = create(:event, location: "123 Nowhere Lane, Atlantis")

        expect(event).to be_persisted
        expect([ event.latitude, event.longitude ]).to eq([ nil, nil ])
        expect(event.geocode_result).to eq(:not_found)
      end
    end

    context "when the Mapbox request fails" do
      before { stub_mapbox_unavailable }

      it "still saves the event, without coordinates" do
        event = create(:event, location: address)

        expect(event).to be_persisted
        expect(event.latitude).to be_nil
        expect(event.geocode_result).to eq(:error)
      end
    end

    context "when the location changes" do
      let!(:event) do
        stub_mapbox_location(address, 40.7295, -73.9972)
        create(:event, location: address)
      end

      it "geocodes the new address" do
        stub_mapbox_location("60 Washington Square S, New York, NY", 40.7290, -73.9985)

        event.update!(location: "60 Washington Square S, New York, NY")

        expect(event.reload.latitude).to eq(BigDecimal("40.7290"))
        expect(event.longitude).to eq(BigDecimal("-73.9985"))
      end

      it "clears coordinates left over from the old address when the new one isn't found" do
        event.update!(location: "123 Nowhere Lane, Atlantis")

        expect(event.reload.latitude).to be_nil
        expect(event.longitude).to be_nil
      end
    end

    context "when the location does not change" do
      it "does not call Mapbox again" do
        event = create(:event, location: address)
        WebMock::RequestRegistry.instance.reset!

        event.update!(title: "Renamed")

        expect(mapbox_geocode_request(address)).not_to have_been_made
      end
    end

    context "when no Mapbox access token is configured" do
      before { allow(MapboxGeocoder).to receive(:access_token).and_return(nil) }

      it "saves the event with its address and makes no Mapbox call" do
        event = create(:event, location: address)

        expect(event.reload.location).to eq(address)
        expect([ event.latitude, event.longitude ]).to eq([ nil, nil ])
        expect(a_request(:get, MapboxHelpers::FORWARD_GEOCODE_URL)).not_to have_been_made
      end
    end

    context "when the host clears the address" do
      it "skips Mapbox, clears the old coordinates and reports nothing" do
        stub_mapbox_location(address, 40.7295, -73.9972)
        event = create(:event, location: address)
        WebMock::RequestRegistry.instance.reset!

        event.update!(location: "")

        expect(a_request(:get, MapboxHelpers::FORWARD_GEOCODE_URL)).not_to have_been_made
        expect([ event.reload.latitude, event.longitude ]).to eq([ nil, nil ])
        expect(event.geocode_result).to be_nil
      end
    end

    context "for an online event" do
      it "skips Mapbox and stores no coordinates" do
        event = create(:event, location: address, online: true)

        expect(mapbox_geocode_request(address)).not_to have_been_made
        expect([ event.latitude, event.longitude ]).to eq([ nil, nil ])
      end

      it "clears the coordinates when an in-person event moves online" do
        stub_mapbox_location(address, 40.7295, -73.9972)
        event = create(:event, location: address)

        event.update!(online: true)

        expect([ event.reload.latitude, event.longitude ]).to eq([ nil, nil ])
      end
    end
  end

  describe "#mappable?" do
    it "is true for an in-person event with coordinates" do
      expect(build(:event, latitude: 40.7295, longitude: -73.9972)).to be_mappable
    end

    it "is false for an in-person event missing a coordinate" do
      expect(build(:event, latitude: 40.7295, longitude: nil)).not_to be_mappable
    end

    it "is false for an online event" do
      expect(build(:event, online: true, latitude: 40.7295, longitude: -73.9972)).not_to be_mappable
    end
  end

  describe ".mappable" do
    let!(:upcoming_in_person) { create(:event) }

    before do
      # Coordinates are written directly so these examples don't depend on geocoding.
      upcoming_in_person.update_columns(latitude: 40.7295, longitude: -73.9972)
    end

    it "includes upcoming in-person events with coordinates" do
      expect(Event.mappable).to contain_exactly(upcoming_in_person)
    end

    it "excludes events without coordinates" do
      create(:event, location: "123 Nowhere Lane, Atlantis")

      expect(Event.mappable).to contain_exactly(upcoming_in_person)
    end

    it "excludes online events" do
      create(:event, online: true).update_columns(latitude: 40.7290, longitude: -73.9985)

      expect(Event.mappable).to contain_exactly(upcoming_in_person)
    end

    it "excludes canceled events" do
      create(:event, status: :canceled).update_columns(latitude: 40.7290, longitude: -73.9985)

      expect(Event.mappable).to contain_exactly(upcoming_in_person)
    end

    def create_mapped_event(**attributes)
      create(:event, **attributes).tap { |event| event.update_columns(latitude: 40.7290, longitude: -73.9985) }
    end

    it "excludes events that have ended" do
      create_mapped_event(starts_at: 1.day.from_now).update_columns(starts_at: 3.hours.ago, ends_at: 1.hour.ago)

      expect(Event.mappable).to contain_exactly(upcoming_in_person)
    end

    it "excludes events without an end time once they have started" do
      create_mapped_event(starts_at: 1.day.from_now).update_columns(starts_at: 2.days.ago)

      expect(Event.mappable).to contain_exactly(upcoming_in_person)
    end

    it "keeps events that have started but not yet ended" do
      in_progress = create_mapped_event(starts_at: 1.day.from_now)
      in_progress.update_columns(starts_at: 1.hour.ago, ends_at: 1.hour.from_now)

      expect(Event.mappable).to contain_exactly(upcoming_in_person, in_progress)
    end
  end
end
