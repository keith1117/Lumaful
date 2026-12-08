class SubscriptionsController < ApplicationController
  before_action :authenticate_user!
  before_action :require_free, only: %i[ checkout create_checkout ]
  before_action :require_premium, only: %i[ cancel destroy resume ]

  # Stripe down or unreachable: nothing changed on either side, so it's safe to retry.
  rescue_from Stripe::StripeError do
    redirect_to subscription_path, alert: t("subscriptions.stripe_unavailable")
  end

  def show
    @plan = current_user.current_plan
    @subscription = current_user.subscription if current_user.premium?
    @checkout = params[:checkout]
  end

  def checkout
  end

  def create_checkout
    checkout = CheckoutSession.reuse_or_start(current_user) do
      Billing.gateway.create_checkout(user: current_user,
        success_url: subscription_url(checkout: "success"), cancel_url: subscription_url(checkout: "canceled"))
    end
    return redirect_to(subscription_path, alert: already_subscribed_message) unless checkout

    redirect_to checkout.url, allow_other_host: true
  end

  def cancel
    @subscription = current_user.subscription
  end

  # Switch to Free: Premium stays until the paid period ends.
  def destroy
    change_renewal(cancel_at_period_end: true) { |gateway, subscription| gateway.cancel_at_period_end(subscription) }
  end

  def resume
    change_renewal(cancel_at_period_end: false) { |gateway, subscription| gateway.resume(subscription) }
  end

  private

  # Tell Stripe first, then store the same setting locally so the page shows
  # it right away. Stripe's subscription.updated webhook confirms it later.
  def change_renewal(cancel_at_period_end:)
    subscription = current_user.subscription
    yield Billing.gateway, subscription
    subscription.update!(cancel_at_period_end: cancel_at_period_end)
    redirect_to subscription_path
  end

  # Checkout is only for users with no subscription, or one that was canceled.
  def require_free
    return unless current_user.subscription&.open?

    redirect_to subscription_path, alert: already_subscribed_message
  end

  def already_subscribed_message
    current_user.reload.premium? ? "You already have Premium." : t("subscriptions.past_due")
  end

  def require_premium
    redirect_to subscription_path, alert: "You are already on the Free plan." unless current_user.premium?
  end
end
