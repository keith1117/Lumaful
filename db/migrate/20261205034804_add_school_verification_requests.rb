class AddSchoolVerificationRequests < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :verified_school_email, :string
    add_index :schools, :name, unique: true

    create_table :school_verification_requests do |t|
      t.references :user, null: false, foreign_key: true, index: false
      t.string :email, null: false
      t.datetime :expires_at, null: false
      t.datetime :used_at
      t.datetime :replaced_at
      t.timestamps

      t.index [ :user_id, :created_at ]
      t.index :user_id, unique: true, where: "used_at IS NULL AND replaced_at IS NULL",
        name: "index_school_verification_requests_on_pending_user"
    end
  end
end
