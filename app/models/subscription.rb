class Subscription < ApplicationRecord
  STATUSES = %w[ active past_due canceled ].freeze

  belongs_to :user

  validates :stripe_subscription_id, presence: true, uniqueness: true
  validates :status, inclusion: { in: STATUSES }

  # Premium while Stripe says active and the paid period hasn't run out.
  # Right after checkout Stripe hasn't sent the period end yet.
  def current?
    status == "active" && (current_period_end.nil? || current_period_end.future?)
  end
end
