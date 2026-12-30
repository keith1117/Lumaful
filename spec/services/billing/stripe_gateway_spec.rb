require "rails_helper"

RSpec.describe Billing::StripeGateway do
  subject(:gateway) { described_class.new(api_key: "sk_test_spec", premium_price_id: "price_premium") }

  let(:user) { create(:user, email: "casey@campus.test") }
  let(:subscription) do
    Subscription.create!(user: user, status: "active", stripe_customer_id: "cus_1", stripe_subscription_id: "sub_1")
  end

  def stripe_json(body)
    { status: 200, headers: { "Content-Type" => "application/json" }, body: body.to_json }
  end

  describe "#create_checkout" do
    it "starts a Premium subscription checkout for the user and returns Stripe's URL" do
      request = stub_request(:post, "https://api.stripe.com/v1/checkout/sessions")
        .with(headers: { "Authorization" => "Bearer sk_test_spec" }) do |req|
          params = Rack::Utils.parse_nested_query(req.body)
          params["mode"] == "subscription" &&
            params["client_reference_id"] == user.id.to_s &&
            params["customer_email"] == "casey@campus.test" &&
            params["line_items"] == { "0" => { "price" => "price_premium", "quantity" => "1" } } &&
            params["success_url"] == "https://lumaful.test/subscription?checkout=success" &&
            params["cancel_url"] == "https://lumaful.test/subscription?checkout=canceled"
        end
        .to_return(stripe_json(id: "cs_1", object: "checkout.session", url: "https://checkout.stripe.com/c/pay/cs_1",
          expires_at: 1_800_000_000))

      session = gateway.create_checkout(user: user,
        success_url: "https://lumaful.test/subscription?checkout=success",
        cancel_url: "https://lumaful.test/subscription?checkout=canceled")

      expect(session).to eq(id: "cs_1", url: "https://checkout.stripe.com/c/pay/cs_1", expires_at: 1_800_000_000)
      expect(request).to have_been_made.once
    end
  end

  describe "#cancel_at_period_end" do
    it "asks Stripe to end the subscription when the paid period is over" do
      request = stub_request(:post, "https://api.stripe.com/v1/subscriptions/sub_1")
        .with(body: { "cancel_at_period_end" => "true" })
        .to_return(stripe_json(id: "sub_1", object: "subscription", cancel_at_period_end: true))

      gateway.cancel_at_period_end(subscription)

      expect(request).to have_been_made.once
    end
  end

  describe "#cancel_now" do
    it "cancels the subscription in Stripe immediately" do
      request = stub_request(:delete, "https://api.stripe.com/v1/subscriptions/sub_1")
        .to_return(stripe_json(id: "sub_1", object: "subscription", status: "canceled"))

      gateway.cancel_now(subscription)

      expect(request).to have_been_made.once
    end
  end

  describe "#resume" do
    it "asks Stripe to keep renewing the subscription" do
      request = stub_request(:post, "https://api.stripe.com/v1/subscriptions/sub_1")
        .with(body: { "cancel_at_period_end" => "false" })
        .to_return(stripe_json(id: "sub_1", object: "subscription", cancel_at_period_end: false))

      gateway.resume(subscription)

      expect(request).to have_been_made.once
    end
  end

  describe "#subscription" do
    it "fetches the subscription's current state from Stripe" do
      stub_request(:get, "https://api.stripe.com/v1/subscriptions/sub_1")
        .to_return(stripe_json(id: "sub_1", object: "subscription", status: "active",
          cancel_at_period_end: false, current_period_end: 1_800_000_000))

      expect(gateway.subscription("sub_1")).to include(id: "sub_1", status: "active", current_period_end: 1_800_000_000)
    end
  end

  it "reads its keys from the environment by default" do
    stub_const("ENV", ENV.to_h.merge("STRIPE_SECRET_KEY" => "sk_test_env", "STRIPE_PREMIUM_PRICE_ID" => "price_env"))

    expect(described_class.new).to have_attributes(api_key: "sk_test_env", premium_price_id: "price_env")
  end
end
