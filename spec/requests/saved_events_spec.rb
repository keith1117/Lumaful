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
    occupied_spots = event.event_rsvps.going.where(admission_state: "confirmed").count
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

  describe "viewing the saved list" do
    it "shows the same New York start time on the saved list and event details" do
      event.update!(starts_at: Time.utc(2027, 4, 8, 22))
      member.saved_events.create!(event: event)
      log_in(member)

      get saved_events_path
      saved_time = Nokogiri::HTML(response.body).at_css("[data-saved-event] time").text
      expect(saved_time).to eq("April 8, 2027 at 6:00 PM")

      get event_path(event)
      details = Nokogiri::HTML(response.body).at_css("#event_#{event.id}")
      expect(details.text).to include(saved_time)
    end

    it "shows the latest details and link for only the member's saves" do
      member.saved_events.create!(event: event)
      other_event = Event.create!(user: event.user, title: "Poetry Reading", visibility: Event::PUBLIC_VISIBILITY)
      other_member.saved_events.create!(event: other_event)
      event.update!(title: "Updated Campus Game Night", starts_at: Time.utc(2027, 4, 8, 22), location: "Library Commons")
      log_in(member)

      get saved_events_path

      expect(response).to have_http_status(:ok)
      entries = Nokogiri::HTML(response.body).css("[data-saved-event]")
      expect(entries.size).to eq(1)
      expect(entries.first.at_css("a")["href"]).to eq(event_path(event))
      expect(entries.first.text).to include(event.title, "April 8, 2027 at 6:00 PM", event.location)
      expect(response.body).not_to include(other_event.title)
    end

    it "keeps a save visible between visits when the event has no time or location" do
      event.update!(starts_at: nil, location: nil)
      member.saved_events.create!(event: event)
      log_in(member)

      get saved_events_path
      expect(response.body).to include(event.title)
      get events_path
      get saved_events_path
      expect(response).to have_http_status(:ok)
      expect(response.body).to include(event.title)
    end

    it "offers a link to browse events when the member has no saves" do
      other_member.saved_events.create!(event: event)
      log_in(member)

      get saved_events_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("No saved events yet.")
      expect(response.body).not_to include(event.title)
      browse_link = Nokogiri::HTML(response.body).at_css("a[href='#{events_path}']")
      expect(browse_link&.text).to eq("Browse events")
    end
  end

  describe "removing a save" do
    let(:save) { member.saved_events.create!(event: event) }
    let(:removal_path) { saved_event_path(save) }

    it "removes only the selected save and returns the member to the list" do
      other_event = Event.create!(user: event.user, title: "Poetry Reading", visibility: Event::PUBLIC_VISIBILITY)
      remaining_save = member.saved_events.create!(event: other_event)
      other_member_save = other_member.saved_events.create!(event: event)
      log_in(member)

      delete removal_path

      expect(response).to have_http_status(:see_other)
      expect(response).to redirect_to(saved_events_path)
      expect(member.saved_events.ids).to eq([ remaining_save.id ])
      expect(SavedEvent.exists?(other_member_save.id)).to be(true)
      expect(Event.exists?(event.id)).to be(true)
      follow_redirect!
      expect(response.body).to include("Event removed from saved events.", other_event.title)
      expect(response.body).not_to include(event.title)
    end

    it "shows the empty state after removing the last visible save" do
      log_in(member)

      delete removal_path

      expect(response).to redirect_to(saved_events_path)
      follow_redirect!
      expect(response.body).to include("No saved events yet.")
    end

    it "returns forbidden without revealing or removing another member's save" do
      other_member_save = other_member.saved_events.create!(event: event)
      log_in(member)

      delete saved_event_path(other_member_save)

      expect(response).to have_http_status(:forbidden)
      expect(response.body).not_to include(event.title, event.location, event_path(event))
      expect(SavedEvent.exists?(other_member_save.id)).to be(true)
    end

    it "redirects a visitor to sign in and keeps the saved record" do
      delete removal_path

      expect(response).to redirect_to(new_user_session_path)
      expect(SavedEvent.exists?(save.id)).to be(true)
    end

    it "returns not found for a removed save" do
      log_in(member)
      save.destroy!

      delete removal_path

      expect(response).to have_http_status(:not_found)
    end
  end

  describe "viewing a saved event's status" do
    include ActiveSupport::Testing::TimeHelpers

    before do
      member.saved_events.create!(event: event)
      log_in(member)
    end

    it "shows Canceled on the saved entry and its details page" do
      event.update!(ends_at: 2.weeks.from_now, status: :canceled)

      get saved_events_path
      entry = Nokogiri::HTML(response.body).at_css("[data-saved-event]")
      expect(entry.text).to include("Canceled")
      expect(entry.at_css("a")["href"]).to eq(event_path(event))

      get event_path(event)
      expect(response).to have_http_status(:ok)
      expect(response.body).to include(event.title, "Canceled")
    end

    it "shows Ended once a published event reaches its scheduled end" do
      ends_at = Time.utc(2027, 4, 9)
      event.update!(starts_at: ends_at - 2.hours, ends_at: ends_at)

      travel_to(ends_at - 1.second) do
        get saved_events_path
        expect(response.body).to include(event.title)
        expect(response.body).not_to include("Ended")
      end

      travel_to(ends_at) do
        get saved_events_path
        expect(response.body).to include(event.title, "Ended")
        expect(response.body).not_to include("Canceled")
      end
    end

    it "keeps the Canceled label after the scheduled end" do
      event.update!(starts_at: 2.days.ago, ends_at: 1.day.ago, status: :canceled)

      get saved_events_path
      expect(response.body).to include(event.title, "Canceled")
      expect(response.body).not_to include("Ended")
    end

    it "does not mark an event without a scheduled end as ended" do
      event.update!(starts_at: 1.day.ago)

      get saved_events_path
      expect(response.body).to include(event.title)
      expect(response.body).not_to include("Ended")
    end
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

    it "hides a saved event when access is lost and keeps the saved record" do
      member.update!(verified_school: school, school_verified_at: Time.current)
      membership = community.community_memberships.create!(user: member, status: "active")
      save = member.saved_events.create!(event: school_event)
      log_in(member)

      get saved_events_path
      expect(response.body).to include(school_event.title)

      membership.destroy!
      get saved_events_path
      expect(response).to have_http_status(:ok)
      expect(response.body).not_to include(school_event.title, school_event.location, event_path(school_event))
      expect(SavedEvent.exists?(save.id)).to be(true)
      expect(response.body).to include("No saved events yet.")

      get event_path(school_event)
      expect(response).to have_http_status(:forbidden)
    end

    it "restores the original saved entry when the member rejoins the community" do
      member.update!(verified_school: school, school_verified_at: Time.current)
      community.community_memberships.create!(user: member)
      other_membership = community.community_memberships.create!(user: other_member)
      original_save = member.saved_events.create!(event: school_event)
      log_in(member)

      delete community_membership_path(community)
      expect(response).to have_http_status(:no_content)
      expect(member.community_memberships.where(community: community)).to be_empty
      expect(CommunityMembership.exists?(other_membership.id)).to be(true)
      expect(member.reload.verified_school_id).to eq(school.id)

      get saved_events_path
      expect(response.body).not_to include(school_event.title)
      expect(SavedEvent.exists?(original_save.id)).to be(true)

      post community_join_path(community)
      expect(response).to have_http_status(:no_content)

      get saved_events_path
      entries = Nokogiri::HTML(response.body).css("[data-saved-event]")
      expect(entries.map { |entry| entry.at_css("a")["href"] }).to eq([ event_path(school_event) ])
      expect(member.saved_events.where(event: school_event).ids).to eq([ original_save.id ])
    end

    it "reactivates an existing membership when an eligible member rejoins" do
      member.update!(verified_school: school, school_verified_at: Time.current)
      membership = community.community_memberships.create!(user: member, status: "inactive")
      log_in(member)

      post community_join_path(community)

      expect(response).to have_http_status(:no_content)
      expect(membership.reload.status).to eq("active")
      expect(member.community_memberships.where(community: community).ids).to eq([ membership.id ])
    end

    it "rejects joining without a verified school" do
      log_in(member)

      post community_join_path(community)

      expect(response).to have_http_status(:forbidden)
      expect(member.community_memberships).to be_empty
    end

    it "rejects joining with a different verified school" do
      member.update!(verified_school: School.create!(name: "Example College"), school_verified_at: Time.current)
      log_in(member)

      post community_join_path(community)

      expect(response).to have_http_status(:forbidden)
      expect(member.community_memberships).to be_empty
    end
  end
end
