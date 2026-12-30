require "rails_helper"

RSpec.describe "Deleting an account with a subscription", type: :request do
  let(:owner) { create(:user) }
  let(:gateway) { Billing::FakeGateway.new }

  before do
    allow(Billing).to receive(:gateway).and_return(gateway)
    sign_in owner
  end

  def subscribe(status: "active")
    Subscription.activate!(user: owner, stripe_customer_id: "cus_1", stripe_subscription_id: "sub_1")
      .tap { |subscription| subscription.update!(status: status) }
  end

  it "cancels the Stripe subscription right away so it stops billing" do
    subscription = subscribe

    expect { delete user_path(owner) }.to change(User, :count).by(-1)
    expect(gateway.immediate_cancellations).to eq([ subscription.stripe_subscription_id ])
  end

  it "cancels a past-due subscription too, since Stripe is still trying to bill it" do
    subscribe(status: "past_due")

    delete user_path(owner)

    expect(gateway.immediate_cancellations).to eq([ "sub_1" ])
  end

  it "doesn't call Stripe when there is nothing to cancel" do
    subscribe(status: "canceled")

    delete user_path(owner)

    expect(gateway.immediate_cancellations).to be_empty
    expect(User.exists?(owner.id)).to be(false)
  end

  it "keeps the account and asks to try again when Stripe can't be reached" do
    subscribe
    allow(gateway).to receive(:cancel_now).and_raise(Stripe::APIConnectionError.new("timeout"))

    expect { delete user_path(owner) }.not_to change(User, :count)
    expect(response).to redirect_to(user_path(owner))
    expect(flash[:alert]).to eq("We couldn't reach Stripe. Nothing was charged. Please try again.")
  end
end
