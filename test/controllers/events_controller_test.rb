require "test_helper"

class EventsControllerTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    @event = events(:one)
  end

  test "should get index" do
    get events_url
    assert_response :success
  end

  test "should get new" do
    sign_in @event.user
    get new_event_url
    assert_response :success
  end

  test "visitors must sign in to open the event form" do
    get new_event_url
    assert_redirected_to new_user_session_url
  end

  test "creates an event for the signed in host when a different user ID is submitted" do
    host = @event.user
    sign_in host

    assert_difference("Event.count") do
      post events_url, params: { event: {
        title: @event.title,
        location: @event.location,
        starts_at: @event.starts_at,
        visibility: @event.visibility,
        user_id: users(:two).id
      } }
    end

    created_event = Event.last
    assert_redirected_to event_url(created_event)
    assert_equal host.id, created_event.user_id
  end

  test "should show event" do
    get event_url(@event)
    assert_response :success
  end

  test "should get edit" do
    sign_in @event.user
    get edit_event_url(@event)
    assert_response :success
  end

  test "keeps the event host when a different user ID is submitted on update" do
    host = @event.user
    sign_in host

    patch event_url(@event), params: { event: { location: "Room 310", user_id: users(:two).id } }

    assert_redirected_to event_url(@event)
    assert_equal "Room 310", @event.reload.location
    assert_equal host.id, @event.user_id
  end

  test "should destroy event" do
    sign_in @event.user
    assert_difference("Event.count", -1) do
      delete event_url(@event)
    end

    assert_redirected_to events_url
  end

  test "only the host may edit or delete a public event" do
    sign_in users(:two)

    get edit_event_url(@event)
    assert_response :forbidden

    assert_no_difference("Event.count") do
      delete event_url(@event)
    end
    assert_response :forbidden
  end
end
