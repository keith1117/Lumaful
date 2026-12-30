# Steps for features/subscription_management.feature.
#
# Signed-in scenarios go through the real sign-in form. Stripe is represented
# by signed webhook requests posted straight to the app, the same way Stripe
# delivers them, so no network access or Stripe account is needed.

# --- Accounts and plans ------------------------------------------------------

Given("I am signed in as {string} on the Free plan") do |email|
  bdd_assign_plan(bdd_user(email), "Free")
  bdd_sign_in(email)
  expect(page).to have_content("Signed in successfully.")
end

Given("I am signed in as {string} with Premium renewing in {int} days") do |email, days|
  bdd_premium_subscription(bdd_user(email), period_end: days.days.from_now)
  bdd_sign_in(email)
  expect(page).to have_content("Signed in successfully.")
end

Given("I am signed in as {string} with Premium ending in {int} days") do |email, days|
  bdd_premium_subscription(bdd_user(email), period_end: days.days.from_now, cancel_at_period_end: true)
  bdd_sign_in(email)
  expect(page).to have_content("Signed in successfully.")
end

Given("I am signed in as {string} with a Premium subscription that ended {int} days ago") do |email, days|
  bdd_premium_subscription(bdd_user(email), period_end: days.days.ago, status: "canceled")
  bdd_sign_in(email)
  expect(page).to have_content("Signed in successfully.")
end

# Clears the first session so the sign-in form is shown again, even once
# Devise redirects signed-in users away from it.
When("I sign in again as {string} on the Free plan") do |email|
  Capybara.reset_session!
  step %(I am signed in as "#{email}" on the Free plan)
end

Given("{string} hosts these upcoming events:") do |email, table|
  table.hashes.each do |row|
    bdd_create_event(row.fetch("title"), host_email: email)
      .update!(featured: row.fetch("featured") == "true")
  end
end

# --- Subscription pages ------------------------------------------------------

When("I open my subscription page") do
  visit AccountBddHelpers::SUBSCRIPTION_PATH
end

When("I return from a successful checkout") do
  visit "#{AccountBddHelpers::SUBSCRIPTION_PATH}?checkout=success"
end

When("I return from a canceled checkout") do
  visit "#{AccountBddHelpers::SUBSCRIPTION_PATH}?checkout=canceled"
end

# Crafted requests use the signed-in browser session, so they check the
# server-side rules rather than only whether a button is hidden.
When("I request a Premium checkout directly") do
  page.driver.submit :post, "#{AccountBddHelpers::SUBSCRIPTION_PATH}/checkout", {}
end

When("I request a switch to Free directly") do
  page.driver.submit :delete, AccountBddHelpers::SUBSCRIPTION_PATH, {}
end

When("I submit an account update for {string} that sets the plan to Premium") do |email|
  user = User.find_by!(email: email)
  premium = Plan.find_or_create_by!(name: "Premium")
  page.driver.submit :patch, "/users/#{user.id}", { user: { name: user.name, plan_id: premium.id } }
end

Then("I should be offered a(n) {string} button") do |label|
  expect(page).to have_button(label)
end

Then("I should see the renewal date {int} days from today") do |days|
  expect(page).to have_content("Renews on #{bdd_long_date(days.days.from_now)}")
end

Then("I should see that Premium ends {int} days from today") do |days|
  expect(page).to have_content(
    "Premium ends on #{bdd_long_date(days.days.from_now)}. You keep Premium features until then.")
end

# --- Stripe webhooks ---------------------------------------------------------

When("Stripe confirms a Premium checkout for {string}") do |email|
  @stripe_response = bdd_post_stripe_webhook(bdd_checkout_completed_event(email))
  expect(@stripe_response.status).to eq(200)
end

When("Stripe sends the same Premium checkout confirmation for {string} again") do |email|
  @stripe_response = bdd_post_stripe_webhook(bdd_checkout_completed_event(email))
  expect(@stripe_response.status).to eq(200)
end

When("someone sends a Premium checkout webhook for {string} with an invalid signature") do |email|
  @stripe_response = bdd_post_stripe_webhook(bdd_checkout_completed_event(email), secret: "whsec_wrong_secret")
end

When("Stripe reports that the subscription for {string} has ended") do |email|
  subscription = User.find_by!(email: email).subscription
  event = bdd_stripe_event("customer.subscription.deleted",
    id: subscription.stripe_subscription_id, customer: subscription.stripe_customer_id,
    status: "canceled", cancel_at_period_end: false,
    current_period_end: Time.current.to_i)
  @stripe_response = bdd_post_stripe_webhook(event)
  expect(@stripe_response.status).to eq(200)
end

Then("the webhook should be rejected with status {int}") do |status|
  expect(@stripe_response.status).to eq(status)
end

# --- Stored state ------------------------------------------------------------

Then("{string} should have Premium access") do |email|
  expect(User.find_by!(email: email).reload).to be_premium
end

Then("{string} should not have Premium access") do |email|
  expect(User.find_by!(email: email).reload).not_to be_premium
end

Then("{string} should be on the Free plan") do |email|
  expect(User.find_by!(email: email).reload.plan.name).to eq("Free")
end

Then("{string} should have no subscription record") do |email|
  expect(Subscription.where(user: User.find_by!(email: email)).count).to eq(0)
end

Then("{string} should have exactly {int} active subscription(s)") do |email, count|
  expect(Subscription.where(user: User.find_by!(email: email), status: "active").count).to eq(count)
end

Then("the subscription for {string} should be set to cancel at period end") do |email|
  expect(User.find_by!(email: email).subscription.reload.cancel_at_period_end).to be(true)
end

Then("the subscription for {string} should not be set to cancel") do |email|
  expect(User.find_by!(email: email).subscription.reload.cancel_at_period_end).to be(false)
end

Then("{string} should still host {int} events") do |email, count|
  expect(Event.where(user: User.find_by!(email: email)).count).to eq(count)
end

Then("none of the events hosted by {string} should be Featured") do |email|
  expect(Event.where(user: User.find_by!(email: email), featured: true).count).to eq(0)
end
