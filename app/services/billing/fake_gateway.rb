module Billing
  # Used in tests: remembers what would have been sent to Stripe.
  class FakeGateway
    attr_reader :checkouts, :cancellations, :resumptions, :stripe_subscriptions, :immediate_cancellations

    def initialize
      @stripe_subscriptions = {}
      @immediate_cancellations = []
      @checkouts = []
      @cancellations = []
      @resumptions = []
    end

    def checkout_url
      "https://checkout.stripe.test/session"
    end

    def create_checkout(user:, success_url:, cancel_url:)
      checkouts << { user: user, success_url: success_url, cancel_url: cancel_url }
      { id: "cs_fake_#{checkouts.size}", url: checkout_url, expires_at: 24.hours.from_now.to_i }
    end

    # Unknown ids look like a fresh, active monthly subscription.
    def subscription(stripe_subscription_id)
      stripe_subscriptions.fetch(stripe_subscription_id) do
        { id: stripe_subscription_id, status: "active", cancel_at_period_end: false,
          current_period_end: 1.month.from_now.to_i }
      end
    end

    def cancel_at_period_end(subscription)
      cancellations << subscription
    end

    def cancel_now(subscription)
      immediate_cancellations << subscription.stripe_subscription_id
    end

    def resume(subscription)
      resumptions << subscription
    end
  end
end
