require "rails_helper"

RSpec.describe "Saving events", type: :request do
  let(:password) { "CampusExample123!" }
  let(:member) { User.create!(name: "UserA", email: "usera@example.test", password: password) }
  let(:other_member) { User.create!(name: "UserB", email: "userb@example.test", password: password) }
  let(:event) do
    host = User.create!(name: "Event Host", email: "host@example.test")
    Event.create!(
      user: host,
      title: "Campus Game Night",
      starts_at: 1.week.from_now,
      location: "Room 204",
      visibility: Event.defined_enums.fetch("visibility", {}).fetch("public", 0)
    )
  end
  let(:save_path) { event_saved_event_path(event) }

  def log_in(account)
    post user_session_path, params: { user: { email: account.email, password: password } }
    expect(response).to have_http_status(:redirect)
  end

  it "creates a saved event for the member who is signed in" do
    log_in(member)
    expect { post save_path }.to change { SavedEvent.where(user: member, event: event).count }.by(1)
    expect(response).to redirect_to(event_path(event))
    follow_redirect!
    expect(response.body).to include("Event saved.")

    get saved_events_path
    expect(response).to have_http_status(:ok)
    expect(response.body).to include(event.title)
  end

  it "redirects a visitor to sign in without saving the event" do
    expect { post save_path }.not_to change(SavedEvent, :count)
    expect(response).to redirect_to("/users/sign_in")
    follow_redirect!
    expect(response).to have_http_status(:ok)
    expect(response.body).to include('name="user[email]"')
  end

  it "keeps the same saved record when the member saves again" do
    log_in(member)
    original_save = member.saved_events.create!(event: event)

    expect { post save_path }.not_to change(SavedEvent, :count)
    expect(response).to redirect_to(event_path(event))
    expect(member.saved_events.where(event: event).ids).to eq([ original_save.id ])
  end

  it "lets another member save the same event independently" do
    member.saved_events.create!(event: event)
    log_in(other_member)

    expect { post save_path }.to change(other_member.saved_events, :count).by(1)
    expect(SavedEvent.where(event: event).pluck(:user_id)).to match_array([ member.id, other_member.id ])
  end

  it "keeps the existing RSVP and number of open spots when saving" do
    event.update!(capacity: 5)
    rsvp = event.event_rsvps.create!(user: member, status: 0, admission_state: "confirmed")
    log_in(member)

    expect { post save_path }.not_to change { rsvp.reload.attributes }
    expect(response).to redirect_to(event_path(event))
    occupied_spots = event.event_rsvps.where(status: 0, admission_state: "confirmed").count
    expect(event.reload.capacity - occupied_spots).to eq(4)
  end

  it "leaves a member who only saves off the event guest list" do
    event.event_rsvps.create!(user: other_member, status: 0, admission_state: "confirmed")
    log_in(member)

    expect { post save_path }.not_to change(EventRsvp, :count)
    expect(response).to redirect_to(event_path(event))
    follow_redirect!

    guest_list = Nokogiri::HTML(response.body).at_css("[data-guest-list]")
    expect(guest_list).to be_present
    expect(guest_list.text).to include(other_member.name)
    expect(guest_list.text).not_to include(member.name)
  end

  context "with a school community event" do
    let(:school) { School.create!(name: "Example University") }
    let(:community) { Community.create!(school: school, name: "Film Club") }
    let(:school_event) do
      event.update!(title: "Film Club Screening", community: community, visibility: 2)
      event
    end

    it "denies saving and viewing for a verified student without membership" do
      member.update!(verified_school: school, school_verified_at: Time.current)
      log_in(member)

      expect { post event_saved_event_path(school_event) }.not_to change(SavedEvent, :count)
      expect(response).to have_http_status(:forbidden)
      expect(response.body).not_to include(school_event.title, school_event.location)

      get event_path(school_event)
      expect(response).to have_http_status(:forbidden)
      expect(response.body).not_to include(school_event.title)

      get events_path(format: :json)
      expect(response).to have_http_status(:ok)
      expect(response.body).not_to include(school_event.title)
    end

    it "denies saving for a member verified at a different school" do
      member.update!(verified_school: School.create!(name: "Example College"), school_verified_at: Time.current)
      community.community_memberships.create!(user: member, status: "active")
      log_in(member)

      expect { post event_saved_event_path(school_event) }.not_to change(SavedEvent, :count)
      expect(response).to have_http_status(:forbidden)
    end

    it "lets a verified student with active membership view and save the event" do
      member.update!(verified_school: school, school_verified_at: Time.current)
      community.community_memberships.create!(user: member, status: "active")
      log_in(member)

      get event_path(school_event)
      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Save event")

      expect { post event_saved_event_path(school_event) }.to change(member.saved_events, :count).by(1)
      expect(response).to redirect_to(event_path(school_event))

      get saved_events_path
      expect(response).to have_http_status(:ok)
      expect(response.body).to include(school_event.title)
    end
  end
end
