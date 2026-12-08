class IndexBuddyRequestsOnEventAndPair < ActiveRecord::Migration[8.1]
  # The old index let Jacob -> Priya and Priya -> Jacob both exist. Sorting the
  # two ids with LEAST/GREATEST makes it one pair no matter who sent it.
  def change
    remove_index :buddy_requests, [ :event_id, :sender_id, :receiver_id ], unique: true
    add_index :buddy_requests, "event_id, LEAST(sender_id, receiver_id), GREATEST(sender_id, receiver_id)",
              unique: true, name: "index_buddy_requests_on_event_and_pair"
  end
end
