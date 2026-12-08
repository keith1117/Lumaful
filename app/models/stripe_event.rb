# Stripe ids of webhook events already handled. Stripe can deliver the same
# event more than once, and late, so each one is only applied the first time.
class StripeEvent < ApplicationRecord
  # True the first time an event id is seen. The savepoint keeps the outer
  # transaction usable after the unique index rejects a repeat.
  def self.record(stripe_event_id)
    transaction(requires_new: true) { create!(stripe_event_id: stripe_event_id) }
    true
  rescue ActiveRecord::RecordNotUnique
    false
  end
end
