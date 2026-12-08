module Billing
  # Used in tests: remembers what would have been sent to Stripe.
  class FakeGateway
    attr_reader :checkouts, :cancellations, :resumptions

    def initialize
      @checkouts = []
      @cancellations = []
      @resumptions = []
    end

    def checkout_url
      "https://checkout.stripe.test/session"
    end

    def create_checkout(user:, success_url:, cancel_url:)
      checkouts << { user: user, success_url: success_url, cancel_url: cancel_url }
      checkout_url
    end

    def cancel_at_period_end(subscription)
      cancellations << subscription
    end

    def resume(subscription)
      resumptions << subscription
    end
  end
end
