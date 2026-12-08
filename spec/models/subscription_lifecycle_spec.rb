require "rails_helper"

RSpec.describe Subscription, "starting and ending Premium" do
  let(:user) { create(:user) }

  def activate
    Subscription.activate!(user: user, stripe_customer_id: "cus_1", stripe_subscription_id: "sub_1")
  end

  describe ".activate!" do
    it "creates an active subscription and moves the user to Premium" do
      expect { activate }.to change(Subscription, :count).by(1)

      expect(user.reload).to be_premium
      expect(user.plan).to eq(Plan.premium)
    end

    it "does nothing new when Stripe confirms the same subscription twice" do
      activate

      expect { activate }.not_to change(Subscription, :count)
      expect(user.reload.subscription.status).to eq("active")
    end

    it "reuses the user's row when they upgrade again with a new Stripe subscription" do
      first = activate
      first.update!(current_period_end: 3.days.ago, cancel_at_period_end: true)
      first.end!

      again = Subscription.activate!(user: user, stripe_customer_id: "cus_1", stripe_subscription_id: "sub_2")

      expect(Subscription.where(user: user).count).to eq(1)
      expect(again).to have_attributes(id: first.id, stripe_subscription_id: "sub_2", status: "active",
        cancel_at_period_end: false, current_period_end: nil)
      expect(user.reload).to be_premium
    end
  end

  describe ".activate! with a late confirmation for an old subscription" do
    it "keeps the current subscription when the old checkout is confirmed again" do
      Subscription.activate!(user: user, stripe_customer_id: "cus_1", stripe_subscription_id: "sub_1").end!
      current = Subscription.activate!(user: user, stripe_customer_id: "cus_1", stripe_subscription_id: "sub_2")
      current.update!(current_period_end: 20.days.from_now.change(usec: 0))

      Subscription.activate!(user: user, stripe_customer_id: "cus_1", stripe_subscription_id: "sub_1")

      expect(current.reload).to have_attributes(stripe_subscription_id: "sub_2", status: "active",
        current_period_end: 20.days.from_now.change(usec: 0))
      expect(Subscription.where(user: user).count).to eq(1)
      expect(user.reload).to be_premium
    end

    it "keeps a canceled subscription canceled when its old checkout is confirmed again" do
      Subscription.activate!(user: user, stripe_customer_id: "cus_1", stripe_subscription_id: "sub_1").end!

      Subscription.activate!(user: user, stripe_customer_id: "cus_1", stripe_subscription_id: "sub_1")

      expect(user.reload.subscription.status).to eq("canceled")
      expect(user).not_to be_premium
      expect(user.plan).to eq(Plan.free)
    end
  end

  describe "#end!" do
    let!(:subscription) { activate }
    let!(:featured) { create(:event, user: user, featured: true) }
    let!(:plain) { create(:event, user: user, featured: false) }
    let!(:someone_elses) { create(:event, featured: true) }

    before { subscription.end! }

    it "cancels the subscription and moves the user to Free" do
      expect(subscription.reload.status).to eq("canceled")
      expect(user.reload).not_to be_premium
      expect(user.plan).to eq(Plan.free)
    end

    it "clears Featured on the user's events but keeps every event" do
      expect(user.events.count).to eq(2)
      expect(user.events.where(featured: true)).to be_empty
    end

    it "leaves other hosts' Featured events alone" do
      expect(someone_elses.reload).to be_featured
    end
  end
end

RSpec.describe User, "active event limit" do
  let(:user) { create(:user) }

  before { create_list(:event, 3, user: user) }

  it "counts the events the user is still hosting" do
    create(:event, user: user).cancel!

    expect(user.active_hosted_events_count).to eq(3)
  end

  it "is over the Free limit with 3 active events" do
    expect(user).to be_over_event_limit
  end

  it "is within the Premium limit with 3 active events" do
    Subscription.activate!(user: user, stripe_customer_id: "cus_1", stripe_subscription_id: "sub_1")

    expect(user.reload).not_to be_over_event_limit
  end
end
