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

  test "should create event" do
    sign_in @event.user
    assert_difference("Event.count") do
      post events_url, params: { event: { location: @event.location, starts_at: @event.starts_at, title: @event.title, visibility: @event.visibility } }
    end

    assert_redirected_to event_url(Event.last)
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

  test "should update event" do
    sign_in @event.user
    patch event_url(@event), params: { event: { location: @event.location, starts_at: @event.starts_at, title: @event.title, visibility: @event.visibility } }
    assert_redirected_to event_url(@event)
  end

  test "should cancel event" do
    sign_in @event.user
    patch cancel_event_url(@event)

    assert_redirected_to event_url(@event)
    assert @event.reload.canceled?
  end
end
