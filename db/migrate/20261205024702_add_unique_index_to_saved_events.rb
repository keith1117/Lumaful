class AddUniqueIndexToSavedEvents < ActiveRecord::Migration[8.1]
  def change
    add_index :saved_events, [ :user_id, :event_id ], unique: true
  end
end
