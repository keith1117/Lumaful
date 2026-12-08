class AddRoleAndPlanToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :role, :integer, null: false, default: 0
    add_reference :users, :plan, foreign_key: true
  end
end
