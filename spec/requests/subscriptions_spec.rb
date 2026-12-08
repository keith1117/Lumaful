require "rails_helper"

RSpec.describe "Subscription page", type: :request do
  let(:user) { create(:user) }
  let(:gateway) { Billing::FakeGateway.new }

  before { allow(Billing).to receive(:gateway).and_return(gateway) }

  def long_date(time)
    time.to_date.strftime("%B %-d, %Y")
  end

  def subscribe(period_end: 20.days.from_now, **attributes)
    Subscription.activate!(user: user, stripe_customer_id: "cus_1", stripe_subscription_id: "sub_1")
      .tap { |subscription| subscription.update!(current_period_end: period_end, **attributes) }
  end

  def body_text
    response.parsed_body.text.squish
  end

  def buttons
    response.parsed_body.css("button, input[type=submit]").map { |node| node.text.presence || node["value"] }.map(&:strip)
  end

  context "as a visitor" do
    it "sends me to sign in for every subscription page" do
      get subscription_path
      expect(response).to redirect_to(new_user_session_path)

      post checkout_subscription_path
      expect(response).to redirect_to(new_user_session_path)

      delete subscription_path
      expect(response).to redirect_to(new_user_session_path)
    end
  end

  context "on the Free plan" do
    before { sign_in user }

    it "shows the Free plan, its limit, and an upgrade button" do
      get subscription_path

      expect(body_text).to include("Current plan: Free", "Host up to 2 active events")
      expect(buttons).to include("Upgrade to Premium")
      expect(buttons).not_to include("Switch to Free")
    end

    it "shows Free once a Premium subscription has ended" do
      subscribe(period_end: 3.days.ago, status: "canceled")

      get subscription_path

      expect(body_text).to include("Current plan: Free")
    end

    it "warns when hosting more active events than Free allows" do
      create_list(:event, 4, user: user)

      get subscription_path

      expect(body_text).to include("You are hosting 4 active events. The Free plan allows 2.",
        "You can't publish new events until you are below the limit.")
    end

    it "reviews the Premium price before paying" do
      get checkout_subscription_path

      expect(body_text).to include("Premium: $5.00 per month")
      expect(buttons).to include("Continue to secure payment")
    end

    it "submits the payment form without Turbo so the browser can follow the redirect to Stripe" do
      get checkout_subscription_path

      form = response.parsed_body.css("form").find { |f| f.text.include?("Continue to secure payment") }
      expect(form["data-turbo"]).to eq("false")
    end

    it "sends me to Stripe Checkout with links back to this page" do
      post checkout_subscription_path

      expect(response).to redirect_to(gateway.checkout_url)
      expect(gateway.checkouts.last).to include(user: user,
        success_url: subscription_url(checkout: "success"), cancel_url: subscription_url(checkout: "canceled"))
    end

    it "sends both of two quick submissions to the same checkout so only one can be paid" do
      2.times { post checkout_subscription_path }

      expect(gateway.checkouts.size).to eq(1)
      expect(response).to redirect_to(gateway.checkout_url)
      expect(CheckoutSession.where(user: user).count).to eq(1)
    end

    it "starts no second session when the payment is confirmed while a second checkout is in flight" do
      post checkout_subscription_path
      # The second request has passed require_free; the paid webhook lands before it takes the lock.
      allow(CheckoutSession).to receive(:reuse_or_start).and_wrap_original do |original, member, &start|
        CheckoutSession.where(user: member).delete_all
        Subscription.activate!(user: member, stripe_customer_id: "cus_1", stripe_subscription_id: "sub_1")
        original.call(member, &start)
      end

      post checkout_subscription_path
      follow_redirect!

      expect(gateway.checkouts.size).to eq(1)
      expect(CheckoutSession.where(user: user)).to be_empty
      expect(body_text).to include("You already have Premium.")
    end

    it "asks me to try again when Stripe can't be reached to start checkout" do
      allow(gateway).to receive(:create_checkout).and_raise(Stripe::APIConnectionError.new("connection refused"))

      post checkout_subscription_path
      follow_redirect!

      expect(body_text).to include("We couldn't reach Stripe. Nothing was charged. Please try again.")
    end

    it "says the payment is still being confirmed after returning from Stripe" do
      get subscription_path(checkout: "success")

      expect(body_text).to include("We're confirming your payment.", "Current plan: Free")
    end

    it "explains a canceled checkout" do
      get subscription_path(checkout: "canceled")

      expect(body_text).to include("Your payment was not completed. You are still on the Free plan.")
    end

    it "refuses to switch to Free again" do
      delete subscription_path
      follow_redirect!

      expect(body_text).to include("You are already on the Free plan.")
      expect(gateway.cancellations).to be_empty
    end

    it "does not show the switch confirmation page" do
      get cancel_subscription_path

      expect(response).to redirect_to(subscription_path)
    end
  end

  context "with a past-due subscription Stripe is still trying to bill" do
    before do
      sign_in user
      subscribe(status: "past_due")
    end

    let(:past_due) { "Your Premium payment is past due. Update your payment details with Stripe instead of starting a new checkout." }

    it "explains the problem instead of offering an upgrade" do
      get subscription_path

      expect(body_text).to include("Current plan: Free", past_due)
      expect(buttons).not_to include("Upgrade to Premium")
    end

    it "refuses a new checkout so they aren't billed twice" do
      post checkout_subscription_path
      follow_redirect!

      expect(body_text).to include(past_due)
      expect(gateway.checkouts).to be_empty
    end

    it "refuses the checkout review page too" do
      get checkout_subscription_path

      expect(response).to redirect_to(subscription_path)
    end
  end

  context "after Premium was canceled" do
    before do
      sign_in user
      subscribe(status: "canceled", period_end: 3.days.ago)
    end

    it "lets them check out again" do
      post checkout_subscription_path

      expect(response).to redirect_to(gateway.checkout_url)
      expect(gateway.checkouts.size).to eq(1)
    end
  end

  context "on Premium" do
    before { sign_in user }

    let!(:subscription) { subscribe }

    it "shows Premium, its limit, the renewal date, and a switch button" do
      get subscription_path

      expect(body_text).to include("Current plan: Premium", "Host up to 5 active events",
        "Renews on #{long_date(20.days.from_now)}")
      expect(buttons).to include("Switch to Free")
      expect(buttons).not_to include("Upgrade to Premium")
    end

    it "does not show the pending message once Stripe has confirmed" do
      get subscription_path(checkout: "success")

      expect(body_text).to include("Current plan: Premium")
      expect(body_text).not_to include("We're confirming your payment.")
    end

    it "refuses a second checkout" do
      post checkout_subscription_path
      follow_redirect!

      expect(body_text).to include("You already have Premium.")
      expect(gateway.checkouts).to be_empty
    end

    it "asks me to confirm before switching to Free" do
      get cancel_subscription_path

      expect(buttons).to include("Confirm switch to Free", "Keep Premium")
    end

    it "keeps Premium until the period ends after switching to Free" do
      delete subscription_path
      follow_redirect!

      expect(subscription.reload.cancel_at_period_end).to be(true)
      expect(gateway.cancellations).to eq([ subscription ])
      expect(body_text).to include(
        "Premium ends on #{long_date(20.days.from_now)}. You keep Premium features until then.")
      expect(buttons).to include("Resume Premium")
      expect(user.reload).to be_premium
    end

    it "leaves Premium unchanged and asks me to try again when Stripe can't be reached" do
      allow(gateway).to receive(:cancel_at_period_end).and_raise(Stripe::APIConnectionError.new("timeout"))

      delete subscription_path
      follow_redirect!

      expect(subscription.reload.cancel_at_period_end).to be(false)
      expect(body_text).to include("We couldn't reach Stripe. Nothing was charged. Please try again.")
    end

    it "resumes Premium before the period ends" do
      subscription.update!(cancel_at_period_end: true)

      patch resume_subscription_path
      follow_redirect!

      expect(subscription.reload.cancel_at_period_end).to be(false)
      expect(gateway.resumptions).to eq([ subscription ])
      expect(body_text).to include("Renews on #{long_date(20.days.from_now)}")
    end
  end
end
