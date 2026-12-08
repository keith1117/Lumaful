class AddUniqueIndexToEventRsvps < ActiveRecord::Migration[8.1]
  def up
    # Keep each member's most recent RSVP to an event before enforcing one per event.
    execute <<~SQL
      DELETE FROM event_rsvps older
      USING event_rsvps newer
      WHERE older.event_id = newer.event_id
        AND older.user_id = newer.user_id
        AND (older.updated_at, older.id) < (newer.updated_at, newer.id)
    SQL

    remove_index :event_rsvps, :event_id
    add_index :event_rsvps, %i[ event_id user_id ], unique: true
  end

  def down
    remove_index :event_rsvps, %i[ event_id user_id ]
    add_index :event_rsvps, :event_id
  end
end
