class AddOpenToBuddiesToEventRsvps < ActiveRecord::Migration[8.1]
  def change
    add_column :event_rsvps, :open_to_buddies, :boolean, default: false, null: false
  end
end
