require "rails_helper"
require Rails.root.join("db/migrate/20261208200100_backfill_free_plan_for_existing_users")

RSpec.describe BackfillFreePlanForExistingUsers do
  def migrate_up
    ActiveRecord::Migration.suppress_messages { described_class.new.migrate(:up) }
  end

  it "puts users who signed up before plans existed on the Free plan" do
    older = create(:user).tap { |user| user.update_column(:plan_id, nil) }

    migrate_up

    expect(older.reload.plan).to eq(Plan.find_by!(name: "Free"))
  end

  it "creates the Free plan if it doesn't exist yet" do
    create(:user).tap { |user| user.update_column(:plan_id, nil) }
    Plan.where(name: "Free").delete_all

    migrate_up

    expect(Plan.where(name: "Free").count).to eq(1)
  end

  it "leaves users who already have a plan alone" do
    premium = Plan.create!(name: "Premium")
    member = create(:user, plan: premium)

    migrate_up

    expect(member.reload.plan).to eq(premium)
  end
end
