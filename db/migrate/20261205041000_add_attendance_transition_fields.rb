class AddAttendanceTransitionFields < ActiveRecord::Migration[8.1]
  def change
    add_column :events, :approval_required, :boolean, default: false, null: false
    add_column :event_rsvps, :confirmed_at, :datetime
  end
end
