require "openssl"

# Fixtures and Stripe webhook helpers for features/subscription_management.feature.
# They use the Plan and Subscription design in docs/subscription_management.md.
# Until those models exist, steps that use them fail with errors naming the
# missing piece, which is the expected red state for this BDD stage.
module AccountBddHelpers
  SUBSCRIPTION_PATH = "/subscription".freeze
  STRIPE_WEBHOOK_PATH = "/webhooks/stripe".freeze
  STRIPE_TEST_SECRET = "whsec_bdd_test_secret".freeze

  def bdd_assign_plan(user, name)
    user.update!(plan: Plan.find_or_create_by!(name: name))
  end

  def bdd_premium_subscription(user, period_end:, status: "active", cancel_at_period_end: false)
    bdd_assign_plan(user, status == "active" ? "Premium" : "Free")
    Subscription.create!(user: user, status: status, current_period_end: period_end,
      cancel_at_period_end: cancel_at_period_end,
      stripe_customer_id: "cus_bdd_#{user.id}", stripe_subscription_id: "sub_bdd_#{user.id}")
  end

  def bdd_long_date(time)
    time.to_date.strftime("%B %-d, %Y")
  end

  def bdd_stripe_event(type, **object)
    { id: "evt_bdd_#{type.tr('.', '_')}_#{object[:id] || object[:client_reference_id]}",
      object: "event", type: type, data: { object: object } }
  end

  def bdd_checkout_completed_event(email)
    user = User.find_by!(email: email)
    bdd_stripe_event("checkout.session.completed",
      id: "cs_bdd_#{user.id}", object: "checkout.session", mode: "subscription",
      client_reference_id: user.id.to_s, customer: "cus_bdd_#{user.id}",
      subscription: "sub_bdd_#{user.id}", payment_status: "paid")
  end

  # Posts a webhook signed with Stripe's scheme: t=<timestamp>,v1=<HMAC-SHA256>.
  # It goes to the app, not the user's browser session, just as Stripe's own
  # request would.
  def bdd_post_stripe_webhook(event, secret: ENV.fetch("STRIPE_WEBHOOK_SECRET"))
    payload = event.to_json
    timestamp = Time.current.to_i
    signature = OpenSSL::HMAC.hexdigest("SHA256", secret, "#{timestamp}.#{payload}")
    Rack::MockRequest.new(Capybara.app).post(STRIPE_WEBHOOK_PATH, input: payload,
      "CONTENT_TYPE" => "application/json",
      "HTTP_STRIPE_SIGNATURE" => "t=#{timestamp},v1=#{signature}")
  end
end

Before("@subscription") do
  ENV["STRIPE_WEBHOOK_SECRET"] ||= AccountBddHelpers::STRIPE_TEST_SECRET
end
