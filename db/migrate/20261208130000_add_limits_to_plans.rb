class AddLimitsToPlans < ActiveRecord::Migration[8.1]
  def change
    add_column :plans, :max_active_events, :integer, null: false, default: 2
    add_column :plans, :featured_events, :boolean, null: false, default: false
  end
end
