require "rails_helper"

RSpec.describe "School communities", type: :request do
  let(:password) { "CampusExample123!" }
  let(:school) { School.create!(name: "Example University") }
  let(:community) { Community.create!(name: "Example University Film Club", school: school) }
  let(:member) do
    User.create!(name: "UserA", email: "usera@example.test", password: password,
      verified_school: school, school_verified_at: Time.current)
  end
  let(:other_member) { User.create!(name: "UserB", email: "userb@example.test") }

  before do
    post user_session_path, params: { user: { email: member.email, password: password } }
    expect(response).to have_http_status(:redirect)
  end

  it "lists and opens only communities for the member's verified school" do
    eligible = community
    other_school = School.create!(name: "Example College")
    ineligible = Community.create!(name: "West Film Club", school: other_school)

    get "/api/v1/communities"
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.map { |row| row.fetch("id") }).to eq([ eligible.id ])

    get "/communities/#{ineligible.id}"
    expect(response).to have_http_status(:forbidden)
    expect(response.body).not_to include(ineligible.name)
  end

  it "shows confirmation and the updated joined list after browser join and leave" do
    post community_join_path(community, format: :html)
    expect(response).to redirect_to("/me/communities")
    follow_redirect!
    expect(response.body).to include("Joined Example University Film Club.")

    delete community_membership_path(community, format: :html)
    expect(response).to redirect_to("/me/communities")
    follow_redirect!
    expect(response.body).to include("Left Example University Film Club.")
    expect(Nokogiri::HTML(response.body).css("[data-community-membership]")).to be_empty
    expect(member.reload.verified_school).to eq(school)
  end

  it "hides the community name when an ineligible student has no membership" do
    other_school = School.create!(name: "Example College")
    ineligible = Community.create!(name: "West Film Club", school: other_school)

    delete community_membership_path(ineligible, format: :html)

    expect(response).to redirect_to(my_communities_path)
    expect(response.body).not_to include(ineligible.name)

    follow_redirect!
    expect(response).to have_http_status(:ok)
    expect(response.body).not_to include(ineligible.name)
    expect(response.body).to include("No membership to remove.")
  end

  it "allows the API to change and list only the signed-in member's memberships" do
    other_community = Community.create!(name: "Example University Book Club", school: school)
    other_membership = other_member.community_memberships.create!(community: other_community)

    post "/api/v1/communities/#{community.id}/join"
    expect(response).to have_http_status(:no_content)

    get "/api/v1/me/communities"
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.map { |row| row.fetch("id") }).to eq([ community.id ])

    delete "/api/v1/communities/#{community.id}/membership"
    expect(response).to have_http_status(:no_content)
    expect(member.community_memberships).to be_empty
    expect(CommunityMembership.exists?(other_membership.id)).to be(true)
  end
end
