class AddActivityKindToEventPosts < ActiveRecord::Migration[8.1]
  def change
    add_column :event_posts, :activity_kind, :string, default: "comment", null: false
  end
end
