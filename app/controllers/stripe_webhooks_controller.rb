# Stripe calls this, not a browser, so there is no session or CSRF token.
# The Stripe-Signature header proves the request came from Stripe.
class StripeWebhooksController < ActionController::API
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

  def handle(type, object)
    case type
    when "checkout.session.completed"
      user = User.find_by(id: object.client_reference_id)
      return unless user

      subscription = Subscription.activate!(user: user, stripe_customer_id: object.customer,
        stripe_subscription_id: object.subscription)
      return unless subscription.saved_change_to_stripe_subscription_id? # a repeat, nothing new

      # Updates that arrived before this had no row to land on, so take Stripe's current state.
      subscription.sync_from_stripe!(Billing.gateway.subscription(subscription.stripe_subscription_id))
    when "customer.subscription.updated"
      Subscription.find_by(stripe_subscription_id: object.id)&.sync_from_stripe!(object.to_hash)
    when "customer.subscription.deleted"
      Subscription.find_by(stripe_subscription_id: object.id)&.end!
    end
  end
end
