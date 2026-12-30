class RemoveSavedEventsUserIndex < ActiveRecord::Migration[8.1]
  def change
    remove_index :saved_events, column: :user_id
  end
end
