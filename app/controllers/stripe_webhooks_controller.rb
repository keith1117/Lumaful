# Stripe calls this, not a browser, so there is no session or CSRF token.
# The Stripe-Signature header proves the request came from Stripe.
class StripeWebhooksController < ActionController::API
  # Checkout payment statuses that mean the money is in (or none was needed).
  PAID = %w[ paid no_payment_required ].freeze

  def create
    event = Stripe::Webhook.construct_event(request.raw_post, request.headers["Stripe-Signature"].to_s,
      ENV.fetch("STRIPE_WEBHOOK_SECRET"))
    StripeEvent.transaction do
      StripeEvent.create!(stripe_event_id: event.id)
      handle(event.type, event.data.object)
    end
    head :ok
  rescue ActiveRecord::RecordNotUnique
    head :ok # already handled this event
  rescue JSON::ParserError, Stripe::SignatureVerificationError
    head :bad_request
  end

  private

  def start_premium(session)
    user = User.find_by(id: session.client_reference_id)
    return unless user

    # Same lock as starting checkout, so a checkout in flight sees this subscription.
    subscription = user.with_lock do
      CheckoutSession.where(user: user).delete_all
      Subscription.activate!(user: user, stripe_customer_id: session.customer,
        stripe_subscription_id: session.subscription)
    end
    return unless subscription.saved_change_to_stripe_subscription_id? # a repeat, nothing new

    # Updates that arrived before this had no row to land on, so take Stripe's current state.
    subscription.sync_from_stripe!(Billing.gateway.subscription(subscription.stripe_subscription_id))
  end

  def handle(type, object)
    case type
    when "checkout.session.expired"
      CheckoutSession.where(stripe_checkout_session_id: object.id).delete_all
    when "checkout.session.completed", "checkout.session.async_payment_succeeded"
      # Delayed payment methods complete the checkout before the money arrives.
      start_premium(object) if object.payment_status.in?(PAID)
    when "customer.subscription.updated"
      Subscription.find_by(stripe_subscription_id: object.id)&.sync_from_stripe!(object.to_hash)
    when "customer.subscription.deleted"
      Subscription.find_by(stripe_subscription_id: object.id)&.end!
    end
  end
end
