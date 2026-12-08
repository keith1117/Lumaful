class Subscription < ApplicationRecord
  STATUSES = %w[ active past_due canceled ].freeze

  belongs_to :user

  validates :stripe_subscription_id, presence: true, uniqueness: true
  validates :status, inclusion: { in: STATUSES }

  # Called when Stripe confirms a checkout. Stripe can send the same event
  # more than once, so an existing subscription is reused.
  def self.activate!(user:, stripe_customer_id:, stripe_subscription_id:)
    transaction do
      subscription = find_or_initialize_by(stripe_subscription_id: stripe_subscription_id)
      subscription.update!(user: user, stripe_customer_id: stripe_customer_id, status: "active")
      user.update!(plan: Plan.premium)
      subscription
    end
  end

  # Premium while Stripe says active and the paid period hasn't run out.
  # Right after checkout Stripe hasn't sent the period end yet.
  def current?
    status == "active" && (current_period_end.nil? || current_period_end.future?)
  end

  # Premium is over: back to Free, and Featured labels go away. Events stay.
  def end!
    transaction do
      update!(status: "canceled", cancel_at_period_end: false)
      user.update!(plan: Plan.free)
      user.events.where(featured: true).update_all(featured: false)
    end
  end
end
