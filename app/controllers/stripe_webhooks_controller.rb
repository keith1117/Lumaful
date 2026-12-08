# Stripe calls this, not a browser, so there is no session or CSRF token.
# The Stripe-Signature header proves the request came from Stripe.
class StripeWebhooksController < ActionController::API
  def create
    event = Stripe::Webhook.construct_event(request.raw_post, request.headers["Stripe-Signature"].to_s,
      ENV.fetch("STRIPE_WEBHOOK_SECRET"))
    handle(event.type, event.data.object)
    head :ok
  rescue JSON::ParserError, Stripe::SignatureVerificationError
    head :bad_request
  end

  private

  def handle(type, object)
    case type
    when "checkout.session.completed"
      user = User.find_by(id: object.client_reference_id)
      Subscription.activate!(user: user, stripe_customer_id: object.customer, stripe_subscription_id: object.subscription) if user
    when "customer.subscription.updated"
      Subscription.find_by(stripe_subscription_id: object.id)&.update!(status: object.status,
        cancel_at_period_end: object.cancel_at_period_end, current_period_end: Time.zone.at(object.current_period_end))
    when "customer.subscription.deleted"
      Subscription.find_by(stripe_subscription_id: object.id)&.end!
    end
  end
end
