# Stripe calls this, not a browser, so there is no session or CSRF token.
# The Stripe-Signature header proves the request came from Stripe.
class StripeWebhooksController < ActionController::API
  # Checkout payment statuses that mean the money is in (or none was needed).
  PAID = %w[ paid no_payment_required ].freeze
  CHECKOUT_DONE = %w[ checkout.session.completed checkout.session.async_payment_succeeded ].freeze
  LIVE = %w[ active trialing ].freeze

  def create
    event = Stripe::Webhook.construct_event(request.raw_post, request.headers["Stripe-Signature"].to_s,
      ENV.fetch("STRIPE_WEBHOOK_SECRET"))
    object = event.data.object
    # Ask Stripe before opening the transaction, so no locks are held during the call.
    stripe_subscription = paid_checkout?(event.type, object) ? Billing.gateway.subscription(object.subscription) : nil

    StripeEvent.transaction do
      next unless StripeEvent.record(event.id) # already handled

      handle(event.type, object, stripe_subscription)
    end
    head :ok
  rescue JSON::ParserError, Stripe::SignatureVerificationError
    head :bad_request
  rescue Stripe::StripeError
    head :service_unavailable # nothing was applied; Stripe retries later
  end

  private

  # Delayed payment methods complete the checkout before the money arrives.
  def paid_checkout?(type, object)
    type.in?(CHECKOUT_DONE) && object.payment_status.in?(PAID)
  end

  def handle(type, object, stripe_subscription)
    case type
    when "checkout.session.expired"
      CheckoutSession.where(stripe_checkout_session_id: object.id).delete_all
    when *CHECKOUT_DONE
      start_premium(object, stripe_subscription) if stripe_subscription
    when "customer.subscription.updated"
      Subscription.find_by(stripe_subscription_id: object.id)&.sync_from_stripe!(object.to_hash)
    when "customer.subscription.deleted"
      Subscription.find_by(stripe_subscription_id: object.id)&.end!
    end
  end

  def start_premium(session, stripe_subscription)
    return unless stripe_subscription[:status].in?(LIVE) # a late confirmation for one Stripe already ended

    user = User.find_by(id: session.client_reference_id)
    return unless user

    # Same lock as starting checkout, so a checkout in flight sees this subscription.
    subscription = user.with_lock do
      CheckoutSession.where(user: user).delete_all
      Subscription.activate!(user: user, stripe_customer_id: session.customer,
        stripe_subscription_id: session.subscription)
    end
    return unless subscription.saved_change_to_stripe_subscription_id? # a repeat, nothing new

    # Updates that arrived before this had no row to land on, so take Stripe's state.
    subscription.sync_from_stripe!(stripe_subscription)
  end
end
