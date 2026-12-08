# Accounts created before plans existed have no plan. Plain SQL keeps this
# working even if the Plan model changes later.
class BackfillFreePlanForExistingUsers < ActiveRecord::Migration[8.1]
  def up
    execute <<~SQL
      INSERT INTO plans (name, created_at, updated_at) VALUES ('Free', NOW(), NOW())
      ON CONFLICT (name) DO NOTHING
    SQL
    execute "UPDATE users SET plan_id = (SELECT id FROM plans WHERE name = 'Free') WHERE plan_id IS NULL"
  end

  def down
    # Nothing to undo: the users keep a valid plan.
  end
end
