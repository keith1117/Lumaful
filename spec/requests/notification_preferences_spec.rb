require "rails_helper"

RSpec.describe "Notification preferences", type: :request do
  let(:password) { "CampusExample123!" }
  let(:member) { User.create!(name: "UserA", email: "usera@example.test", password: password) }

  before do
    post user_session_path, params: { user: { email: member.email, password: password } }
    expect(response).to have_http_status(:redirect)
  end

  it "shows the default channels without saving preferences" do
    get "/notification_preferences/edit"

    expect(response).to have_http_status(:ok)
    form = Nokogiri::HTML(response.body).at_css("form[data-notification-preferences]")
    expect(form.css('input[name="notification_preference[channels][]"][checked]').map { |input| input["value"] }).to eq([ "in_app" ])
    expect(form.at_css('input[type="checkbox"][name="notification_preference[reminders_enabled]"][checked]')).to be_present
    expect(member.notification_preference).to be_nil
  end

  it "saves channels and rejects an invalid setting without replacing them" do
    patch "/api/v1/me/notification_preference",
      params: { notification_preference: { channels: %w[ email in_app ], reminders_enabled: false } }, as: :json
    expect(response).to have_http_status(:ok)

    patch "/api/v1/me/notification_preference",
      params: { notification_preference: { channels: [ "sms" ], reminders_enabled: "invalid" } }, as: :json
    expect(response).to have_http_status(:unprocessable_content)
    expect(member.reload.notification_preference).to have_attributes(channels: %w[ email in_app ], reminders_enabled: false)
  end

  it "rejects attempts to write another account's preferences" do
    other = User.create!(name: "UserB", email: "userb@example.test")
    patch "/api/v1/me/notification_preference",
      params: { notification_preference: { user_id: other.id, channels: [ "email" ] } }, as: :json

    expect(response).to have_http_status(:forbidden)
    expect(other.notification_preference).to be_nil
    expect(member.notification_preference).to be_nil
  end
end
