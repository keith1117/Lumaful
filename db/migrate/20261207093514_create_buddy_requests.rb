class CreateBuddyRequests < ActiveRecord::Migration[8.1]
  def change
    create_table :buddy_requests do |t|
      # No separate event_id index, the unique index below already starts with event_id.
      t.references :event, null: false, foreign_key: true, index: false
      t.references :sender, null: false, foreign_key: { to_table: :users }
      t.references :receiver, null: false, foreign_key: { to_table: :users }
      t.integer :status, default: 0, null: false

      t.timestamps
    end
    add_index :buddy_requests, [ :event_id, :sender_id, :receiver_id ], unique: true
  end
end
