module Billing
  # Talks to Stripe. Needs STRIPE_SECRET_KEY and STRIPE_PREMIUM_PRICE_ID.
  class StripeGateway
    attr_reader :api_key, :premium_price_id

    def initialize(api_key: ENV["STRIPE_SECRET_KEY"], premium_price_id: ENV["STRIPE_PREMIUM_PRICE_ID"])
      @api_key = api_key
      @premium_price_id = premium_price_id
    end

    # Returns the new session's id, URL and expiry (epoch seconds).
    def create_checkout(user:, success_url:, cancel_url:)
      session = client.v1.checkout.sessions.create(
        mode: "subscription",
        line_items: [ { price: premium_price_id, quantity: 1 } ],
        client_reference_id: user.id.to_s,
        customer_email: user.email,
        success_url: success_url,
        cancel_url: cancel_url
      )
      { id: session.id, url: session.url, expires_at: session.expires_at }
    end

    # The subscription's current state, as a hash with symbol keys.
    def subscription(stripe_subscription_id)
      client.v1.subscriptions.retrieve(stripe_subscription_id).to_hash
    end

    def cancel_at_period_end(subscription)
      client.v1.subscriptions.update(subscription.stripe_subscription_id, cancel_at_period_end: true)
    end

    # Ends the subscription in Stripe now, with no further renewals.
    def cancel_now(subscription)
      client.v1.subscriptions.cancel(subscription.stripe_subscription_id)
    end

    def resume(subscription)
      client.v1.subscriptions.update(subscription.stripe_subscription_id, cancel_at_period_end: false)
    end

    private

    def client
      @client ||= Stripe::StripeClient.new(api_key)
    end
  end
end
