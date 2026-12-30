class CreateCheckoutSessions < ActiveRecord::Migration[8.1]
  def change
    create_table :checkout_sessions do |t|
      t.references :user, null: false, foreign_key: true, index: { unique: true }
      t.string :stripe_checkout_session_id, null: false
      t.string :url, null: false
      t.datetime :expires_at, null: false
      t.timestamps
    end
    add_index :checkout_sessions, :stripe_checkout_session_id, unique: true
  end
end
