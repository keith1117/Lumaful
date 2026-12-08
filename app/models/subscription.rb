class Subscription < ApplicationRecord
  STATUSES = %w[ active past_due canceled ].freeze
  # Stripe has more statuses than we need. Anything not listed here means the
  # subscription isn't paid up, so it is stored as past_due.
  FROM_STRIPE = { "active" => "active", "trialing" => "active", "canceled" => "canceled" }.freeze

  belongs_to :user

  validates :stripe_subscription_id, presence: true, uniqueness: true
  validates :status, inclusion: { in: STATUSES }

  # Called when Stripe confirms a checkout. Stripe can send the same event
  # more than once, so a known Stripe id is reused. Each user keeps one row:
  # upgrading again after Premium was canceled moves that row to the new id.
  def self.activate!(user:, stripe_customer_id:, stripe_subscription_id:)
    transaction do
      existing = find_by(stripe_subscription_id: stripe_subscription_id)
      # Already activated once. Its status now comes from subscription updates
      # (it may be past due or canceled), so a repeated confirmation changes nothing.
      return existing if existing

      subscription = existing || find_or_initialize_by(user: user)
      # A different id while the row is still open is a late retry for an
      # older checkout (Stripe can redeliver events), so keep the current one.
      return subscription if subscription.persisted? && subscription.open? &&
        subscription.stripe_subscription_id != stripe_subscription_id

      if subscription.stripe_subscription_id != stripe_subscription_id
        subscription.assign_attributes(stripe_subscription_id: stripe_subscription_id,
          current_period_end: nil, cancel_at_period_end: false)
      end
      subscription.update!(user: user, stripe_customer_id: stripe_customer_id, status: "active")
      user.update!(plan: Plan.premium)
      subscription
    end
  end

  # Stripe still has it (active or past due), so a new checkout would bill twice.
  def open?
    status != "canceled"
  end

  # Premium while Stripe says active and the paid period hasn't run out.
  # Right after checkout Stripe hasn't sent the period end yet.
  def current?
    status == "active" && (current_period_end.nil? || current_period_end.future?)
  end

  # Copies a Stripe subscription object (as a hash with symbol keys).
  def sync_from_stripe!(data)
    return self unless open? # Stripe never reopens a canceled subscription

    status = FROM_STRIPE.fetch(data[:status], "past_due")
    return end! if status == "canceled" # back to Free, Featured cleared

    period_end = data[:current_period_end] || data.dig(:items, :data, 0, :current_period_end)
    update!(status: status,
      cancel_at_period_end: data[:cancel_at_period_end] || false,
      current_period_end: period_end ? Time.zone.at(period_end) : current_period_end)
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
