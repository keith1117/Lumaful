require "test_helper"

class UsersControllerTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    @user = users(:one)
  end

  test "should get index" do
    get users_url
    assert_response :success
  end

  test "should get new" do
    get new_user_url
    assert_response :success
  end

  test "should create user" do
    assert_difference("User.count") do
      post users_url, params: { user: { email: @user.email, name: @user.name } }
    end

    assert_redirected_to user_url(User.last)
  end

  test "should show user" do
    get user_url(@user)
    assert_response :success
  end

  test "should get edit" do
    sign_in @user
    get edit_user_url(@user)
    assert_response :success
  end

  test "should update user" do
    sign_in @user
    patch user_url(@user), params: { user: { name: "Updated name" } }
    assert_redirected_to user_url(@user)
    assert_equal "Updated name", @user.reload.name
  end

  test "should destroy user" do
    sign_in @user
    assert_difference("User.count", -1) do
      delete user_url(@user)
    end

    assert_redirected_to users_url
  end

  test "visitors must sign in to open account settings" do
    get edit_user_url(@user)
    assert_redirected_to new_user_session_url
  end

  test "only the account owner may manage their account" do
    sign_in users(:two)

    get edit_user_url(@user)
    assert_response :forbidden

    assert_no_changes -> { @user.reload.name } do
      patch user_url(@user), params: { user: { name: "Another name" } }
    end
    assert_response :forbidden

    assert_no_difference("User.count") do
      delete user_url(@user)
    end
    assert_response :forbidden
  end
end
