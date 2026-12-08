class AddCheckedInAtToEventRsvps < ActiveRecord::Migration[8.1]
  def change
    add_column :event_rsvps, :checked_in_at, :datetime
  end
end
