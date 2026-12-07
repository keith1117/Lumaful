require "rails_helper"

RSpec.describe "Who can RSVP", type: :request do
  let(:sample_school) { School.create!(name: "Example University") }
  let(:community) { Community.create!(name: "Example University Community", school: sample_school) }
  let(:school_event) { create(:event, visibility: :school_only, community: community) }
  let(:member) { create(:user) }

  before { sign_in member }

  def verify(user, school)
    user.update!(verified_school_id: school.id, school_verified_at: Time.current)
  end

  context "for a school-only event" do
    it "asks a member who isn't school-verified to verify, and records nothing" do
      put event_attendance_path(school_event), params: { status: "going" }

      expect(response).to have_http_status(:forbidden)
      expect(response.body).to include("Verify your school email to RSVP to this event.")
      expect(school_event.event_rsvps).to be_empty
    end

    it "refuses a member verified at a different school" do
      verify(member, School.create!(name: "Columbia"))

      put event_attendance_path(school_event), params: { status: "going" }

      expect(response).to have_http_status(:forbidden)
      expect(school_event.event_rsvps).to be_empty
    end

    it "accepts a verified member of the event's school community" do
      verify(member, sample_school)
      CommunityMembership.create!(user: member, community: community, status: "active")

      put event_attendance_path(school_event), params: { status: "going" }

      expect(response).to redirect_to(event_path(school_event))
      expect(school_event.rsvp_for(member).status).to eq(EventRsvp::GOING)
    end
  end

  context "for someone else's private event" do
    it "refuses the RSVP without revealing the event" do
      private_event = create(:event, visibility: :private)

      put event_attendance_path(private_event), params: { status: "going" }

      expect(response).to have_http_status(:forbidden)
      expect(response.body).to include("You do not have access to this event.")
      expect(private_event.event_rsvps).to be_empty
    end
  end
end
