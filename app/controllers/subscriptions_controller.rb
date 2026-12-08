class SubscriptionsController < ApplicationController
  PAST_DUE = "Your Premium payment is past due. Update your payment details with Stripe instead of starting a new checkout.".freeze

  before_action :authenticate_user!
  before_action :require_free, only: %i[ checkout create_checkout ]
  before_action :require_premium, only: %i[ cancel destroy resume ]

  def show
    @plan = current_user.current_plan
    @subscription = current_user.subscription if current_user.premium?
    @checkout = params[:checkout]
  end

  def checkout
  end

  def create_checkout
    url = Billing.gateway.create_checkout(user: current_user,
      success_url: subscription_url(checkout: "success"), cancel_url: subscription_url(checkout: "canceled"))
    redirect_to url, allow_other_host: true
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

    redirect_to subscription_path, alert: current_user.premium? ? "You already have Premium." : PAST_DUE
  end

  def require_premium
    redirect_to subscription_path, alert: "You are already on the Free plan." unless current_user.premium?
  end
end
