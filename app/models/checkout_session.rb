# The Stripe Checkout Session a user is part-way through paying. Each user has
# at most one, so submitting checkout again can't create a second payable session.
class CheckoutSession < ApplicationRecord
  belongs_to :user

  # Returns the user's session if it can still be paid; otherwise yields to
  # start a new one in Stripe and stores it. Returns nil if the user already
  # has a subscription. The user row is locked, like payment confirmation, so
  # neither two submissions nor a confirmation landing mid-checkout can slip
  # a second session in.
  def self.reuse_or_start(user)
    user.with_lock do
      next if user.subscription&.open?

      checkout = find_or_initialize_by(user: user)
      next checkout if checkout.persisted? && checkout.payable?

      started = yield
      checkout.update!(stripe_checkout_session_id: started[:id], url: started[:url],
        expires_at: Time.zone.at(started[:expires_at]))
      checkout
    end
  end

  def payable?
    expires_at.future?
  end
end
