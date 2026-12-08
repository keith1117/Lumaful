class SubscriptionsController < ApplicationController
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

  def destroy
    subscription = current_user.subscription
    Billing.gateway.cancel_at_period_end(subscription)
    subscription.update!(cancel_at_period_end: true)
    redirect_to subscription_path
  end

  def resume
    subscription = current_user.subscription
    Billing.gateway.resume(subscription)
    subscription.update!(cancel_at_period_end: false)
    redirect_to subscription_path
  end

  private

  def require_free
    redirect_to subscription_path, alert: "You already have Premium." if current_user.premium?
  end

  def require_premium
    redirect_to subscription_path, alert: "You are already on the Free plan." unless current_user.premium?
  end
end
