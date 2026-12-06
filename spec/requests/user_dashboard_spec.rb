require "rails_helper"

module DashboardSpecIdentity
  def current_user
    request.env.fetch("lumaful.dashboard_spec_user") { super if defined?(super) }
  end
end

ApplicationController.prepend(DashboardSpecIdentity)

RSpec.describe "User dashboard", type: :request do
  let(:member) { User.create!(name: "Avery Member", email: "avery@example.test") }
  let(:other_host) { User.create!(name: "Morgan Host", email: "morgan@example.test") }

  it "lists only the member's hosted events and links to their edit pages" do
    hosted_event = create_event("Campus Mixer", owner: member)
    create_event("Other Host's Event", owner: other_host)

    open_dashboard

    expect(response).to have_http_status(:ok)
    hosting = dashboard_section("hosting")
    expect(hosting.text).to include("Campus Mixer")
    expect(hosting.text).not_to include("Other Host's Event")
    edit_links = hosting.css("a").map { |link| [ link.text, link["href"] ] }
    expect(edit_links).to eq([ [ "Edit Event", edit_event_path(hosted_event) ] ])
  end

  def create_event(title, owner:, starts_at: 10.days.from_now, visibility: 0)
    owner.events.create!(title: title, starts_at: starts_at, visibility: visibility, location: "Campus Center")
  end

  def open_dashboard
    get "/dashboard", env: { "lumaful.dashboard_spec_user" => member }
  end

  def dashboard_section(name)
    Nokogiri::HTML(response.body).at_css("##{name}-events")
  end
end
