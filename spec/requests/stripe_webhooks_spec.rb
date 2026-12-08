require "rails_helper"

RSpec.describe "Stripe webhooks", type: :request do
  let(:secret) { "whsec_spec_secret" }
  let(:user) { create(:user) }

  around do |example|
    previous = ENV["STRIPE_WEBHOOK_SECRET"]
    ENV["STRIPE_WEBHOOK_SECRET"] = secret
    example.run
  ensure
    ENV["STRIPE_WEBHOOK_SECRET"] = previous
  end

  def stripe_event(type, object)
    { id: "evt_#{SecureRandom.hex(4)}", object: "event", type: type, data: { object: object } }
  end

  def checkout_completed(for_user: user, subscription: "sub_1", payment_status: "paid", type: "checkout.session.completed")
    stripe_event(type,
      id: "cs_#{subscription}", object: "checkout.session", mode: "subscription", payment_status: payment_status,
      client_reference_id: for_user.id.to_s, customer: "cus_1", subscription: subscription)
  end

  def subscription_event(type, id, **fields)
    stripe_event("customer.subscription.#{type}", { id: id, object: "subscription" }.merge(fields))
  end

  def deliver(event, signed_with: secret)
    payload = event.to_json
    timestamp = Time.current.to_i
    signature = OpenSSL::HMAC.hexdigest("SHA256", signed_with, "#{timestamp}.#{payload}")
    post stripe_webhook_path, params: payload,
      headers: { "CONTENT_TYPE" => "application/json", "Stripe-Signature" => "t=#{timestamp},v1=#{signature}" }
  end

  describe "checkout.session.completed" do
    it "gives the user Premium" do
      deliver(checkout_completed)

      expect(response).to have_http_status(:ok)
      expect(user.reload).to be_premium
      expect(user.subscription).to have_attributes(stripe_customer_id: "cus_1", stripe_subscription_id: "sub_1")
    end

    it "creates only one subscription when Stripe sends it twice" do
      2.times { deliver(checkout_completed) }

      expect(Subscription.where(user: user).count).to eq(1)
    end

    it "ignores a checkout for an account that no longer exists" do
      gone = create(:user).tap(&:destroy)

      deliver(checkout_completed(for_user: gone))

      expect(response).to have_http_status(:ok)
      expect(Subscription.count).to eq(0)
    end
  end

  describe "customer.subscription.updated" do
    let!(:subscription) do
      Subscription.activate!(user: user, stripe_customer_id: "cus_1", stripe_subscription_id: "sub_1")
    end

    it "copies the renewal date and cancel setting from Stripe" do
      period_end = 20.days.from_now.change(usec: 0)

      deliver(stripe_event("customer.subscription.updated",
        id: "sub_1", object: "subscription", status: "active",
        cancel_at_period_end: true, current_period_end: period_end.to_i))

      expect(subscription.reload).to have_attributes(cancel_at_period_end: true, current_period_end: period_end)
    end

    it "reads the renewal date from the subscription item when Stripe sends it there" do
      period_end = 20.days.from_now.change(usec: 0)

      deliver(stripe_event("customer.subscription.updated",
        id: "sub_1", object: "subscription", status: "active", cancel_at_period_end: false,
        items: { object: "list", data: [ { id: "si_1", object: "subscription_item", current_period_end: period_end.to_i } ] }))

      expect(response).to have_http_status(:ok)
      expect(subscription.reload.current_period_end).to eq(period_end)
    end

    { "trialing" => "active", "unpaid" => "past_due", "incomplete" => "past_due", "paused" => "past_due" }.each do |stripe_status, stored|
      it "stores Stripe's #{stripe_status} status as #{stored}" do
        deliver(stripe_event("customer.subscription.updated",
          id: "sub_1", object: "subscription", status: stripe_status,
          cancel_at_period_end: false, current_period_end: 20.days.from_now.to_i))

        expect(response).to have_http_status(:ok)
        expect(subscription.reload.status).to eq(stored)
      end
    end
  end

  describe "customer.subscription.updated with a canceled status" do
    it "moves the user to Free and clears Featured, like a deletion" do
      Subscription.activate!(user: user, stripe_customer_id: "cus_1", stripe_subscription_id: "sub_1")
      featured = create(:event, user: user, featured: true)

      deliver(subscription_event("updated", "sub_1", status: "canceled", cancel_at_period_end: false,
        current_period_end: Time.current.to_i))

      expect(user.reload).not_to be_premium
      expect(user.plan).to eq(Plan.free)
      expect(featured.reload).not_to be_featured
    end
  end

  describe "customer.subscription.deleted" do
    it "moves the user back to Free" do
      Subscription.activate!(user: user, stripe_customer_id: "cus_1", stripe_subscription_id: "sub_1")

      deliver(stripe_event("customer.subscription.deleted", id: "sub_1", object: "subscription", status: "canceled"))

      expect(response).to have_http_status(:ok)
      expect(user.reload).not_to be_premium
      expect(user.plan).to eq(Plan.free)
    end
  end

  it "activates Premium under the same user lock that checkout uses" do
    expect_any_instance_of(User).to receive(:with_lock).and_call_original

    deliver(checkout_completed)

    expect(user.reload).to be_premium
  end

  it "lets a unique-index error from the handling itself fail, so Stripe retries" do
    allow(Subscription).to receive(:activate!).and_raise(ActiveRecord::RecordNotUnique)

    expect { deliver(checkout_completed) }.to raise_error(ActiveRecord::RecordNotUnique)
    expect(StripeEvent.count).to eq(0)
  end

  describe "pending checkout" do
    let!(:pending) do
      CheckoutSession.create!(user: user, stripe_checkout_session_id: "cs_sub_1",
        url: "https://checkout.stripe.test/cs_sub_1", expires_at: 1.day.from_now)
    end

    it "is cleared once the checkout is paid" do
      deliver(checkout_completed)

      expect(CheckoutSession.exists?(pending.id)).to be(false)
    end

    it "is cleared when Stripe says it expired" do
      deliver(stripe_event("checkout.session.expired", id: "cs_sub_1", object: "checkout.session"))

      expect(CheckoutSession.exists?(pending.id)).to be(false)
    end
  end

  describe "payment status" do
    it "waits when the checkout completed but the payment is still pending" do
      deliver(checkout_completed(payment_status: "unpaid"))

      expect(response).to have_http_status(:ok)
      expect(user.reload).not_to be_premium
      expect(Subscription.count).to eq(0)
    end

    it "gives Premium once the delayed payment succeeds" do
      deliver(checkout_completed(payment_status: "unpaid"))

      deliver(checkout_completed(type: "checkout.session.async_payment_succeeded"))

      expect(user.reload).to be_premium
    end

    it "stays on Free when the delayed payment fails" do
      deliver(checkout_completed(payment_status: "unpaid"))

      deliver(checkout_completed(type: "checkout.session.async_payment_failed", payment_status: "unpaid"))

      expect(user.reload).not_to be_premium
      expect(Subscription.count).to eq(0)
    end

    it "gives Premium when no payment is required" do
      deliver(checkout_completed(payment_status: "no_payment_required"))

      expect(user.reload).to be_premium
    end
  end

  describe "events arriving out of order" do
    let(:gateway) { Billing::FakeGateway.new }
    let(:period_end) { 20.days.from_now.change(usec: 0) }

    before { allow(Billing).to receive(:gateway).and_return(gateway) }

    it "keeps the renewal date when the subscription update arrives before the checkout confirmation" do
      gateway.stripe_subscriptions["sub_1"] = { id: "sub_1", status: "active", cancel_at_period_end: false,
                                                current_period_end: period_end.to_i }
      deliver(subscription_event("updated", "sub_1", status: "active", cancel_at_period_end: false,
        current_period_end: period_end.to_i))

      deliver(checkout_completed)

      expect(user.reload.subscription.current_period_end).to eq(period_end)
      expect(user).to be_premium
    end
  end

  describe "asking Stripe before activating" do
    let(:gateway) { Billing::FakeGateway.new }

    before { allow(Billing).to receive(:gateway).and_return(gateway) }

    it "doesn't reactivate for a late confirmation of a checkout Stripe already canceled" do
      Subscription.activate!(user: user, stripe_customer_id: "cus_1", stripe_subscription_id: "sub_2").end!
      gateway.stripe_subscriptions["sub_1"] = { id: "sub_1", status: "canceled", cancel_at_period_end: false,
                                                current_period_end: 1.day.ago.to_i }

      deliver(checkout_completed(subscription: "sub_1"))

      expect(response).to have_http_status(:ok)
      expect(user.reload).not_to be_premium
      expect(user.subscription).to have_attributes(stripe_subscription_id: "sub_2", status: "canceled")
    end

    it "calls Stripe before opening the database transaction" do
      baseline = ActiveRecord::Base.connection.open_transactions
      allow(gateway).to receive(:subscription).and_wrap_original do |original, *args|
        expect(ActiveRecord::Base.connection.open_transactions).to eq(baseline)
        original.call(*args)
      end

      deliver(checkout_completed)

      expect(user.reload).to be_premium
    end

    it "applies nothing and asks Stripe to retry when Stripe can't be reached" do
      event = checkout_completed
      allow(gateway).to receive(:subscription).and_raise(Stripe::APIConnectionError.new("timeout"))

      deliver(event)

      expect(response).to have_http_status(:service_unavailable)
      expect(user.reload).not_to be_premium
      expect(StripeEvent.count).to eq(0)

      allow(gateway).to receive(:subscription).and_call_original
      deliver(event)

      expect(user.reload).to be_premium
    end
  end

  describe "late and repeated events" do
    it "ignores a redelivery of an event it already handled, even after two cancellations" do
      first_checkout = checkout_completed(subscription: "sub_1")
      deliver(first_checkout)
      deliver(subscription_event("deleted", "sub_1", status: "canceled"))
      deliver(checkout_completed(subscription: "sub_2"))
      deliver(subscription_event("deleted", "sub_2", status: "canceled"))

      deliver(first_checkout)

      expect(response).to have_http_status(:ok)
      expect(user.reload).not_to be_premium
      expect(user.subscription.status).to eq("canceled")
    end

    it "doesn't restore Premium when a checkout confirmation repeats while payment is past due" do
      deliver(checkout_completed)
      deliver(subscription_event("updated", "sub_1", status: "past_due", cancel_at_period_end: false,
        current_period_end: 20.days.from_now.to_i))

      deliver(checkout_completed)

      expect(user.reload.subscription.status).to eq("past_due")
      expect(user).not_to be_premium
    end

    it "doesn't reopen a canceled subscription when a late update arrives" do
      deliver(checkout_completed)
      deliver(subscription_event("deleted", "sub_1", status: "canceled"))

      deliver(subscription_event("updated", "sub_1", status: "active", cancel_at_period_end: false,
        current_period_end: 20.days.from_now.to_i))

      expect(user.reload.subscription.status).to eq("canceled")
      expect(user.subscription).not_to be_open
    end
  end

  it "accepts event types it doesn't handle" do
    deliver(stripe_event("invoice.paid", id: "in_1", object: "invoice"))

    expect(response).to have_http_status(:ok)
  end

  describe "signature checks" do
    it "rejects a webhook signed with the wrong secret" do
      deliver(checkout_completed, signed_with: "whsec_wrong")

      expect(response).to have_http_status(:bad_request)
      expect(user.reload).not_to be_premium
      expect(Subscription.count).to eq(0)
    end

    it "rejects a webhook without a signature" do
      post stripe_webhook_path, params: checkout_completed.to_json, headers: { "CONTENT_TYPE" => "application/json" }

      expect(response).to have_http_status(:bad_request)
      expect(Subscription.count).to eq(0)
    end
  end
end
