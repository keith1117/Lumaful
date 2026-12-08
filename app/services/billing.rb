# Stripe calls go through a gateway so tests never reach the network.
module Billing
  def self.gateway
    Rails.configuration.x.billing_gateway.constantize.new
  end
end
