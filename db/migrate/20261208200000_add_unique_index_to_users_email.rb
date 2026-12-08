class AddUniqueIndexToUsersEmail < ActiveRecord::Migration[8.1]
  def up
    # Rows saved before emails were normalized.
    execute "UPDATE users SET email = LOWER(TRIM(email)) WHERE email <> LOWER(TRIM(email))"

    # The oldest account keeps each address. Later copies get a +duplicate-<id>
    # tag, so nobody loses their account and they can be merged by hand.
    execute <<~SQL
      UPDATE users SET email = CASE
          WHEN POSITION('@' IN users.email) > 0
            THEN REGEXP_REPLACE(users.email, '@', '+duplicate-' || users.id || '@')
          ELSE users.email || '+duplicate-' || users.id
        END
      FROM users older
      WHERE older.email = users.email AND older.id < users.id
    SQL

    add_index :users, :email, unique: true
  end

  def down
    remove_index :users, :email
  end
end
