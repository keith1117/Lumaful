# Stripe ids of webhook events already handled. Stripe can deliver the same
# event more than once, and late, so each one is only applied the first time.
class StripeEvent < ApplicationRecord
end
