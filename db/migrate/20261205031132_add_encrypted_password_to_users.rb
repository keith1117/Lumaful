class AddEncryptedPasswordToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :encrypted_password, :string, default: "", null: false
  end
end
