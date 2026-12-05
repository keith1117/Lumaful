require "rails_helper"

RSpec.describe "School verification", type: :request do
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers

  let(:password) { "CampusExample123!" }
  let(:member) { User.create!(name: "UserA", email: "usera@example.test", password: password) }
  let(:school_email) { "usera@campus.test" }

  around do |example|
    previous_adapter = ActiveJob::Base.queue_adapter
    ActiveJob::Base.queue_adapter = :test
    ActionMailer::Base.deliveries.clear
    example.run
  ensure
    ActionMailer::Base.deliveries.clear
    ActiveJob::Base.queue_adapter = previous_adapter
  end

  def log_in(account)
    post user_session_path, params: { user: { email: account.email, password: password } }
    expect(response).to have_http_status(:redirect)
  end

  def email_token
    mail = ActionMailer::Base.deliveries.last
    url = Nokogiri::HTML(mail.body.decoded).at_css("a[href]")["href"]
    Rack::Utils.parse_query(URI.parse(url).query).fetch("token")
  end

  it "queues one signed link for an approved domain and leaves the account unverified" do
    log_in(member)
    get "/school_verification/new"
    expect(response).to have_http_status(:ok)
    expect(response.body).to include("Unverified")

    perform_enqueued_jobs do
      post "/school_verification", params: { school_verification: { email: "usera@CAMPUS.TEST" } }
    end
    expect(response).to redirect_to("/school_verification/new")
    expect(ActionMailer::Base.deliveries.size).to eq(1)
    expect(ActionMailer::Base.deliveries.last.to.first.downcase).to eq(school_email)
    verification = SchoolVerificationRequest.find_signed(email_token, purpose: :school_verification)
    expect(verification.user).to eq(member)
    expect(verification.expires_at).to be > Time.current
    expect(member.reload.school_verified?).to be(false)
  end

  it "rejects a lookalike domain without replacing a valid request" do
    log_in(member)
    post "/school_verification", params: { school_verification: { email: school_email } }
    expect(response).to have_http_status(:see_other)
    pending = member.school_verification_requests.last

    expect do
      post "/school_verification", params: { school_verification: { email: "usera@campus.test.invalid" } }
    end.not_to have_enqueued_mail(SchoolVerificationMailer)

    expect(response).to have_http_status(:unprocessable_content)
    expect(response.body).to include("approved school domain")
    expect(pending.reload.replaced_at).to be_nil
  end

  it "records the verified school only after the owner confirms the link" do
    log_in(member)
    perform_enqueued_jobs do
      post "/school_verification", params: { school_verification: { email: school_email } }
    end
    expect(response).to have_http_status(:see_other)
    token = email_token

    get "/school_verification/confirm", params: { token: token }
    expect(response).to have_http_status(:ok)
    expect(member.reload.school_verified?).to be(false)

    post "/school_verification/confirm", params: { token: token }
    expect(response).to redirect_to("/school_verification/new")
    expect(member.reload.verified_school.name).to eq("Example University")
    expect(member.verified_school_email).to eq(school_email)
    verified_at = member.school_verified_at

    travel 1.minute do
      post "/school_verification/confirm", params: { token: token }
      expect(response).to have_http_status(:unprocessable_content)
      expect(member.reload.school_verified_at).to eq(verified_at)
    end
  end

  it "shares the sending limit across the website and API and preserves the last permitted link" do
    log_in(member)
    perform_enqueued_jobs do
      3.times do
        post school_verification_path, params: { school_verification: { email: school_email } }
        expect(response).to have_http_status(:see_other)
      end
    end
    pending = member.school_verification_requests.pending.sole
    token = email_token

    expect do
      post "/api/v1/school_verification/request_link", params: { email: school_email }, as: :json
    end.not_to have_enqueued_mail(SchoolVerificationMailer)

    expect(response).to have_http_status(:too_many_requests)
    expect(response.parsed_body.fetch("error")).to match(/try again later/i)
    expect(pending.reload.replaced_at).to be_nil
    expect(member.school_verification_requests.count).to eq(3)

    post "/api/v1/school_verification/confirm", params: { token: token }, as: :json
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch("message")).to eq("School email verified.")
    expect(member.reload.verified_school.name).to eq("Example University")
  end

  it "accepts a new request after the sending window has passed" do
    log_in(member)
    3.times do
      post school_verification_path, params: { school_verification: { email: school_email } }
      expect(response).to have_http_status(:see_other)
    end

    travel 1.hour + 1.minute do
      post "/api/v1/school_verification/request_link", params: { email: school_email }, as: :json
      expect(response).to have_http_status(:accepted)
      expect(member.school_verification_requests.count).to eq(4)
    end
  end
end
