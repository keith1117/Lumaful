require "rails_helper"

RSpec.describe CheckoutSession do
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { create(:user) }
  let(:started) { [] }

  def start_checkout
    CheckoutSession.reuse_or_start(user) do
      started << true
      { id: "cs_#{started.size}", url: "https://checkout.stripe.test/cs_#{started.size}", expires_at: 24.hours.from_now.to_i }
    end
  end

  it { is_expected.to belong_to(:user) }
  it { is_expected.to have_db_index(:user_id).unique }

  it "starts a Stripe session the first time" do
    expect(start_checkout).to have_attributes(stripe_checkout_session_id: "cs_1", url: "https://checkout.stripe.test/cs_1")
    expect(started.size).to eq(1)
  end

  it "reuses the payable session instead of starting a second one" do
    first = start_checkout

    expect(start_checkout).to eq(first)
    expect(started.size).to eq(1)
  end

  it "starts a new session once the old one has expired" do
    start_checkout
    travel(25.hours) { expect(start_checkout.stripe_checkout_session_id).to eq("cs_2") }

    expect(CheckoutSession.where(user: user).count).to eq(1)
  end

  it "locks the user so simultaneous submissions wait for each other" do
    expect(user).to receive(:with_lock).and_call_original

    start_checkout
  end
end
