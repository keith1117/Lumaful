class CreatePlans < ActiveRecord::Migration[8.1]
  def change
    create_table :plans do |t|
      t.string :name, null: false
      t.timestamps
    end
    add_index :plans, :name, unique: true
  end
end
