class AddCanceledAtToEvents < ActiveRecord::Migration[8.1]
  def change
    add_column :events, :canceled_at, :datetime
  end
end
