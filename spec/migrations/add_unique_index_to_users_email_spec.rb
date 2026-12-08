require "rails_helper"
require Rails.root.join("db/migrate/20261208200000_add_unique_index_to_users_email")

RSpec.describe AddUniqueIndexToUsersEmail do
  def migrate(direction)
    ActiveRecord::Migration.suppress_messages { described_class.new.migrate(direction) }
  end

  # Postgres DDL is transactional, so dropping the index here is rolled back after each example.
  before { migrate(:down) }

  # Raw SQL skips the model's email normalization, like rows saved before it existed.
  def stored_with(email)
    create(:user).tap do |user|
      connection = ActiveRecord::Base.connection
      connection.execute("UPDATE users SET email = #{connection.quote(email)} WHERE id = #{user.id}")
    end
  end

  it "keeps the oldest account on a duplicated address and tags the later ones" do
    oldest = stored_with("casey@campus.test")
    copy = stored_with(" CASEY@campus.test ")

    migrate(:up)

    expect(oldest.reload.email).to eq("casey@campus.test")
    expect(copy.reload.email).to eq("casey+duplicate-#{copy.id}@campus.test")
    expect(ActiveRecord::Base.connection.index_exists?(:users, :email, unique: true)).to be(true)
  end

  it "stores every address lowercase without spaces" do
    member = stored_with("  Sam@CAMPUS.test ")

    migrate(:up)

    expect(member.reload.email).to eq("sam@campus.test")
  end

  it "keeps a duplicated value unique even when it has no @" do
    stored_with("not-an-email")
    copy = stored_with("not-an-email")

    migrate(:up)

    expect(copy.reload.email).to eq("not-an-email+duplicate-#{copy.id}")
  end
end
