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
    And I am signed in as "host@example.com"

  # ---------------------------------------------------------------------------
  # Stories 1 and 2: See an event's location on a map and get directions
  # ---------------------------------------------------------------------------

  @happy
  Scenario: An in-person event shows its venue on a map with directions
    Given I have created a public event "Board Game Night" at "70 Washington Square S, New York, NY"
    When I go to the event page for "Board Game Night"
    Then I should see "70 Washington Square S, New York, NY"
    And the event map should show a pin at 40.7295, -73.9972
    And the "Get Directions" link should open directions to 40.7295, -73.9972 in a new tab

  @happy
  Scenario: Changing the address moves the map
    Given I have created a public event "Board Game Night" at "70 Washington Square S, New York, NY"
    When I go to the edit page for "Board Game Night"
    And I fill in "Location" with "60 Washington Square S, New York, NY"
    And I press "Update Event"
    Then the event map should show a pin at 40.7290, -73.9985

  @sad @edge
  Scenario: An address Mapbox can't find is saved without a map
    Given I am on "the new event page"
    When I fill in the event form with valid details for "Mystery Meetup"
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
    When I fill in the event form with valid details for "Rainy Day Games"
    And I press "Create Event"
    Then I should see "Event was successfully created."
    And I should see "70 Washington Square S, New York, NY"
    And I should not see an event map

  @edge
  Scenario: An online event has no map or directions
    Given I am on "the new event page"
    When I fill in the event form with valid details for "Virtual Trivia"
    And I check "Online event"
    And I press "Create Event"
    Then I should see "Online event"
    And I should not see an event map
    And I should not see a "Get Directions" link
    And Mapbox should not have been asked to geocode anything

  # ---------------------------------------------------------------------------
  # Story 3: Browse events on a map
  # ---------------------------------------------------------------------------

  @happy
  Scenario: Switching the events page between map and list views
    Given I have created a public event "Board Game Night" at "70 Washington Square S, New York, NY"
    And I have created a public event "Study Group" at "60 Washington Square S, New York, NY"
    And I have created an event "Virtual Trivia" that is online
    When I go to "the events page"
    And I follow "Map View"
    Then the events map should have 2 pins
    And the events map should have a pin for "Board Game Night" with its date and a link to its page
    And I should see "1 listed event isn't on the map."
    When I follow "List View"
    Then I should not see the events map
    And I should see "Study Group"

  @sad
  Scenario: Visitors only see pins for public events
    Given I have created a public event "Open Mic" at "70 Washington Square S, New York, NY"
    And I have created a private event "Friends Only Dinner" at "60 Washington Square S, New York, NY"
    When I sign out
    And I go to "the events page"
    And I follow "Map View"
    Then the events map should have 1 pin
    And the events map should have a pin for "Open Mic" with its date and a link to its page

  @edge
  Scenario: Canceled, past and online events get no pins
    Given I have created an event "Rained Out Picnic" that has been canceled
    And I have created an event "Last Week's Meetup" that ended 2 days ago
    And I have created an event "Virtual Trivia" that is online
    When I go to "the events page"
    And I follow "Map View"
    Then I should see "No events to show on the map yet."
    And I should not see the events map
