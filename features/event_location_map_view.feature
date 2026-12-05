@event_map
Feature: Event location and map view
  As a user
  I want to see where events are on a map
  So that I know how to get there and can find events near me

  Addresses are geocoded through Mapbox when an event is saved. Mapbox is
  stubbed in these scenarios, so no real requests are made.

  Background:
    Given Mapbox can locate these addresses:
      | address                              | latitude | longitude |
      | 70 Washington Square S, New York, NY | 40.7295  | -73.9972  |
      | 60 Washington Square S, New York, NY | 40.7290  | -73.9985  |
    And Mapbox cannot find "123 Nowhere Lane, Atlantis"
    And I am signed in to manage event maps as "host@example.com"

  # ---------------------------------------------------------------------------
  # Stories 1 and 2: See an event's location on a map and get directions
  # ---------------------------------------------------------------------------

  @happy
  Scenario: An in-person event shows its venue on a map with directions
    Given I have created a public event "Board Game Night" at "70 Washington Square S, New York, NY"
    When I go to the event page for "Board Game Night"
    Then I should see "70 Washington Square S, New York, NY"
    And the event map should show a pin at 40.7295, -73.9972
    And the saved coordinates for "Board Game Night" should be 40.7295, -73.9972
    And the "Get Directions" link should open directions to 40.7295, -73.9972 in a new tab

  @happy
  Scenario: Changing the address moves the map
    Given I have created a public event "Board Game Night" at "70 Washington Square S, New York, NY"
    When I go to the edit page for "Board Game Night"
    And I fill in "Location" with "60 Washington Square S, New York, NY"
    And I press "Update Event"
    Then the event map should show a pin at 40.7290, -73.9985

  @happy
  Scenario: The host sees where the address was placed on the map
    Given I am on "the new event page"
    When I fill in the map event form with valid details for "Board Game Night"
    And I press "Create Event"
    Then I should see "Event was successfully created."
    And I should see "Mapped to 70 Washington Square S, New York, NY. If that's not the right place, edit the address."

  @sad @edge
  Scenario: An address Mapbox can't find is saved without a map
    Given I am on "the new event page"
    When I fill in the map event form with valid details for "Mystery Meetup"
    And I fill in "Location" with "123 Nowhere Lane, Atlantis"
    And I press "Create Event"
    Then I should see "Event was successfully created."
    And I should see "We couldn't find that address on the map. Check the address and try again."
    And I should see "123 Nowhere Lane, Atlantis"
    And I should not see an event map
    And the "Get Directions" link should open directions to "123 Nowhere Lane, Atlantis" in a new tab

  @sad
  Scenario: An event is still saved when Mapbox is unavailable
    Given Mapbox is unavailable
    And I am on "the new event page"
    When I fill in the map event form with valid details for "Rainy Day Games"
    And I press "Create Event"
    Then I should see "Event was successfully created."
    And I should see "70 Washington Square S, New York, NY"
    And I should not see an event map
    And Mapbox should have been asked to geocode "70 Washington Square S, New York, NY"

  @edge
  Scenario: An online event has no map or directions
    Given I am on "the new event page"
    When I fill in the map event form with valid details for "Virtual Trivia"
    And I check "Online event"
    And I press "Create Event"
    Then I should see "Online event"
    And I should not see an event map
    And I should not see a "Get Directions" link
    And Mapbox should not have been asked to geocode anything

  @sad
  Scenario: An in-person event without venue details cannot offer directions
    Given I have created an in-person event "Venue To Be Announced" without venue details
    When I go to the event page for "Venue To Be Announced"
    Then I should see "Venue address unavailable."
    And I should not see a "Get Directions" link

  # ---------------------------------------------------------------------------
  # Story 3: Browse events on a map
  # ---------------------------------------------------------------------------

  @happy
  Scenario: Switching the events page between map and list views
    Given I have created a public event "Board Game Night" with map coordinates 40.7295, -73.9972
    And I have created a public event "Study Group" with map coordinates 40.7290, -73.9985
    And I have created an event "Virtual Trivia" that is online
    When I go to "the events page"
    And I follow "Map View"
    Then the events map should have 2 pins
    And the events map should have a pin for "Board Game Night" with its date and a link to its page
    And the events map should have a pin for "Study Group" with its date and a link to its page
    And I should see "1 listed event isn't on the map."
    When I follow "List View"
    Then I should not see the events map
    And I should see "Study Group"

  # Needs a visibility scope for signed-out visitors (Event.visible_to in PR #62).
  @wip @sad
  Scenario: Visitors only see pins for public events
    Given I have created a public event "Open Mic" with map coordinates 40.7295, -73.9972
    And I have created a private event "Friends Only Dinner" with map coordinates 40.7290, -73.9985
    And I have created a school-only event "School Mixer" with map coordinates 40.7288, -73.999
    When I switch to the map as a visitor
    And I go to "the events page"
    And I follow "Map View"
    Then the events map should have 1 pin
    And the events map should have a pin for "Open Mic" with its date and a link to its page

  # Needs the Event status column for canceled events (event management / PR #62).
  @wip @edge
  Scenario: Canceled, past and online events get no pins
    Given I have created a canceled event "Rained Out Picnic" with map coordinates
    And I have created a past event "Last Week's Meetup" with map coordinates
    And I have created an event "Virtual Trivia" that is online
    When I go to "the events page"
    And I follow "Map View"
    Then I should see "No events to show on the map yet."
    And I should not see the events map
