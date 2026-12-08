class CreateInterests < ActiveRecord::Migration[8.1]
  def change
    create_table :interests do |t|
      t.string :name, null: false

      t.timestamps
    end
    # "Tech" and "tech" count as the same interest.
    add_index :interests, "LOWER(name)", unique: true, name: "index_interests_on_lower_name"
  end
end
