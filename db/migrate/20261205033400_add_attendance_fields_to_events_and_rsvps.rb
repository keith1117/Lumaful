class AddAttendanceFieldsToEventsAndRsvps < ActiveRecord::Migration[8.1]
  def change
    add_column :events, :capacity, :integer
    add_column :event_rsvps, :admission_state, :string
  end
end
