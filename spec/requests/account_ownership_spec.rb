require "rails_helper"

RSpec.describe "Account ownership", type: :request do
  include Devise::Test::IntegrationHelpers

  let(:owner) { User.create!(name: "Account Owner", email: "owner@example.test") }
  let(:other_user) { User.create!(name: "Another User", email: "another@example.test") }

  it "requires visitors to sign in before managing an account" do
    get edit_user_path(owner)
    expect(response).to redirect_to(new_user_session_path)

    patch user_path(owner), params: { user: { name: "Updated Name" } }
    expect(response).to redirect_to(new_user_session_path)

    delete user_path(owner)
    expect(response).to redirect_to(new_user_session_path)
    expect(owner.reload.name).to eq("Account Owner")
  end

  it "allows the owner to edit and update their account" do
    sign_in owner

    get edit_user_path(owner)
    expect(response).to have_http_status(:ok)

    patch user_path(owner), params: { user: { name: "Updated Name" } }
    expect(response).to redirect_to(user_path(owner))
    expect(owner.reload.name).to eq("Updated Name")
  end

  it "allows the owner to delete their account" do
    sign_in owner

    expect { delete user_path(owner) }.to change(User, :count).by(-1)
    expect(response).to redirect_to(users_path)
  end

  it "forbids another user from editing, updating or deleting the account" do
    sign_in other_user

    get edit_user_path(owner)
    expect(response).to have_http_status(:forbidden)

    patch user_path(owner), params: { user: { name: "Updated Name" } }
    expect(response).to have_http_status(:forbidden)

    delete user_path(owner)
    expect(response).to have_http_status(:forbidden)
    expect(owner.reload.name).to eq("Account Owner")
  end
end
