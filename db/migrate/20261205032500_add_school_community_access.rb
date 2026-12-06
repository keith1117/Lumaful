class AddSchoolCommunityAccess < ActiveRecord::Migration[8.1]
  def change
    create_table :schools do |t|
      t.string :name, null: false
      t.timestamps
    end

    create_table :communities do |t|
      t.string :name, null: false
      t.references :school, foreign_key: true
      t.timestamps
    end

    create_table :community_memberships do |t|
      t.references :user, null: false, foreign_key: true, index: false
      t.references :community, null: false, foreign_key: true
      t.string :status, default: "active", null: false
      t.timestamps
      t.index [ :user_id, :community_id ], unique: true
    end

    add_reference :users, :verified_school, foreign_key: { to_table: :schools }
    add_column :users, :school_verified_at, :datetime
    add_reference :events, :community, foreign_key: true
  end
end
