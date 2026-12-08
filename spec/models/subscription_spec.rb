require "rails_helper"

RSpec.describe Subscription do
  include ActiveSupport::Testing::TimeHelpers

  let(:user) { create(:user) }

  def subscription(**attributes)
    Subscription.new({ user: user, status: "active", stripe_customer_id: "cus_1",
                       stripe_subscription_id: "sub_1", current_period_end: 20.days.from_now }.merge(attributes))
  end

  describe "validations" do
    subject { subscription }

    it { is_expected.to belong_to(:user) }
    it { is_expected.to validate_presence_of(:stripe_subscription_id) }
    it { is_expected.to validate_uniqueness_of(:stripe_subscription_id) }
    it { is_expected.to validate_inclusion_of(:status).in_array(%w[ active past_due canceled ]) }

    it "does not cancel at period end unless asked" do
      expect(Subscription.new.cancel_at_period_end).to be(false)
    end
  end

  describe "#current?" do
    it "is true while active and inside the paid period" do
      expect(subscription).to be_current
    end

    it "is true while active before Stripe has sent a period end" do
      expect(subscription(current_period_end: nil)).to be_current
    end

    it "is false once the paid period is over" do
      expect(subscription(current_period_end: 1.day.ago)).not_to be_current
    end

    it "is false when canceled or past due" do
      expect(subscription(status: "canceled")).not_to be_current
      expect(subscription(status: "past_due")).not_to be_current
    end
  end
end

RSpec.describe User, "Premium access" do
  let(:user) { create(:user) }

  def subscribe(**attributes)
    Subscription.create!({ user: user, status: "active", stripe_customer_id: "cus_1",
                           stripe_subscription_id: "sub_1", current_period_end: 20.days.from_now }.merge(attributes))
  end

  it { is_expected.to have_one(:subscription).dependent(:destroy) }

  it "is not Premium without a subscription" do
    expect(user).not_to be_premium
    expect(user.current_plan).to eq(Plan.free)
  end

  it "is Premium with a current subscription" do
    subscribe

    expect(user.reload).to be_premium
    expect(user.current_plan).to eq(Plan.premium)
  end

  it "is not Premium once the subscription has ended" do
    subscribe(status: "canceled", current_period_end: 3.days.ago)

    expect(user.reload).not_to be_premium
    expect(user.current_plan).to eq(Plan.free)
  end

  it "stays Premium until the period ends after choosing to switch to Free" do
    subscribe(cancel_at_period_end: true)

    expect(user.reload).to be_premium
  end
end
