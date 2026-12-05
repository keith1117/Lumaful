class CreateSavedEvents < ActiveRecord::Migration[8.1]
  def change
    create_table :saved_events do |t|
      t.references :user, :event, null: false, foreign_key: true

      t.timestamps
    end
  end
end
