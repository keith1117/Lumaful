class AddLocationDetailsToEvents < ActiveRecord::Migration[8.1]
  def change
    add_column :events, :online, :boolean, default: false, null: false
    add_column :events, :latitude, :decimal, precision: 10, scale: 6
    add_column :events, :longitude, :decimal, precision: 10, scale: 6
  end
end
