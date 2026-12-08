@event_management
Feature: Event creation and management
  As a host
  I want to create, edit and cancel the events I run
  So that attendees always see accurate information about them

  A user becomes the host of an event by creating it. Free users can host
  up to 2 active events and Premium users up to 5. An active event is
  published, not canceled and not yet ended.

  Background:
    Given I am signed in as "host@example.com"

  # ---------------------------------------------------------------------------
  # Story 1: Create an event
  # ---------------------------------------------------------------------------

  @create @happy
  Scenario: Host creates an event with valid details
    Given I am on "the new event page"
    When I fill in "Title" with "Board Game Night"
    And I fill in "Starts at" with a time 3 days from now
    And I fill in "Location" with "70 Washington Square S, New York, NY"
    And I select "Public" from "Visibility"
    And I press "Create Event"
    Then I should be on the event page for "Board Game Night"
    And I should see "Event was successfully created."
    And I should see "Board Game Night"
    And I should see "70 Washington Square S, New York, NY"
    And "host@example.com" should be the host of "Board Game Night"

  @create @happy
  Scenario: Visitors see new public events but not private ones
    Given I have created a public event "Open Mic"
    And I have created a private event "Friends Only Dinner"
    When I sign out
    And I go to "the events page"
    Then I should see "Open Mic"
    And I should not see "Friends Only Dinner"

  @create @sad
  Scenario: Host cannot create an event without a title
    Given I am on "the new event page"
    When I fill in the event form with valid details
    And I fill in "Title" with ""
    And I press "Create Event"
    Then I should see "Title can't be blank"
    And no event should have been created

  @create @sad
  Scenario: Host cannot create an event that starts in the past
    Given I am on "the new event page"
    When I fill in the event form with valid details for "Yesterday's Meetup"
    And I fill in "Starts at" with a time 1 day ago
    And I press "Create Event"
    Then I should see "Start time must be in the future"
    And no event should have been created

  @wip @create @edge
  Scenario Outline: Host at their plan's active-event limit cannot create another event
    Given I am on the <plan> plan
    And I already host <limit> active events
    When I go to "the new event page"
    Then I should see "You've reached the <plan> plan's limit of <limit> active events."
    And I should not see a "Create Event" button
    When I submit a valid event creation request for "Extra Event"
    Then I should see "You've reached the <plan> plan's limit of <limit> active events."
    And I should still host <limit> events

    Examples:
      | plan    | limit |
      | Free    | 2     |
      | Premium | 5     |

  # ---------------------------------------------------------------------------
  # Story 2: Edit an event I host
  # ---------------------------------------------------------------------------

  @edit @happy
  Scenario: Host updates the details of their event
    Given I have created a public event "Board Game Night"
    And "guest@example.com" has RSVPed "Going" to "Board Game Night"
    When I go to the edit page for "Board Game Night"
    And I fill in "Title" with "Board Game Marathon"
    And I fill in "Location" with "60 Washington Square S, New York, NY"
    And I select "Private" from "Visibility"
    And I press "Update Event"
    Then I should see "Event was successfully updated."
    And I should see "Board Game Marathon"
    And I should see "60 Washington Square S, New York, NY"
    And "Board Game Marathon" should still have 1 RSVP

  @edit @sad
  Scenario: A user who is not the host cannot edit the event
    Given "other@example.com" has created a public event "Their Event"
    When I go to the event page for "Their Event"
    Then I should not see an "Edit" link
    When I go to the edit page for "Their Event"
    Then I should see "You are not authorized to manage this event."
    And I should not see an "Update Event" button

  @edit @sad
  Scenario: Host cannot save an event with its title cleared
    Given I have created a public event "Board Game Night"
    When I go to the edit page for "Board Game Night"
    And I fill in "Title" with ""
    And I press "Update Event"
    Then I should see "Title can't be blank"
    And the event "Board Game Night" should be unchanged

  @edit @edge
  Scenario: An event that has already ended cannot be edited
    Given I have created an event "Last Week's Meetup" that ended 2 days ago
    When I go to the event page for "Last Week's Meetup"
    Then I should not see an "Edit" link
    When I go to the edit page for "Last Week's Meetup"
    Then I should see "You are not authorized to manage this event."

  # ---------------------------------------------------------------------------
  # Story 3: Cancel an event I host
  # ---------------------------------------------------------------------------

  @cancel @happy
  Scenario: Host cancels their event
    Given I have created a public event "Board Game Night"
    And "guest@example.com" has RSVPed "Going" to "Board Game Night"
    When I go to the event page for "Board Game Night"
    And I press "Cancel Event"
    Then I should see "Event was canceled."
    And I should see "Canceled"
    And the event "Board Game Night" should be canceled, not deleted
    And "Board Game Night" should still have 1 RSVP

  @cancel @sad
  Scenario: A user who is not the host cannot cancel the event
    Given "other@example.com" has created a public event "Their Event"
    When I go to the event page for "Their Event"
    Then I should not see a "Cancel Event" button
    When I send a cancel request for "Their Event"
    Then I should see "You are not authorized to manage this event."
    And the event "Their Event" should not be canceled

  @wip @cancel @edge
  Scenario: Canceling an event frees a slot under the hosting limit
    Given I am on the Free plan
    And I have created a public event "Board Game Night"
    And I have created a public event "Study Group"
    When I submit a valid event creation request for "Trivia Night"
    Then I should see "You've reached the Free plan's limit of 2 active events."
    And I should still host 2 events
    When I go to the event page for "Board Game Night"
    And I press "Cancel Event"
    And I submit a valid event creation request for "Trivia Night"
    Then I should see "Event was successfully created."
    And I should still host 3 events

  # ---------------------------------------------------------------------------
  # Story 4: Add an event graphic
  # ---------------------------------------------------------------------------

  @graphic @happy
  Scenario Outline: Host creates an event with a JPEG or PNG graphic
    Given I am on "the new event page"
    When I fill in the event form with valid details for "Art Walk"
    And I attach the file "<file>" to "Graphic"
    And I press "Create Event"
    Then I should see "Event was successfully created."
    And I should see the event graphic "<file>"
    When I go to "the events page"
    Then the card for "Art Walk" should show the graphic "<file>"

    Examples:
      | file           |
      | cover.jpg      |
      | cover.png      |

  @graphic @happy
  Scenario: An event without a graphic shows the placeholder image
    Given I have created a public event "Plain Event"
    When I go to the event page for "Plain Event"
    Then I should see the placeholder event graphic
    When I go to "the events page"
    Then the card for "Plain Event" should show the placeholder graphic

  @graphic @sad
  Scenario: Host cannot upload a file that is not an image
    Given I am on "the new event page"
    When I fill in the event form with valid details for "Art Walk"
    And I attach the file "flyer.pdf" to "Graphic"
    And I press "Create Event"
    Then I should see "Graphic must be a JPEG or PNG image"
    And no event should have been created

  @graphic @edge
  Scenario: Host cannot upload an image larger than 5 MB
    Given I am on "the new event page"
    When I fill in the event form with valid details for "Art Walk"
    And I attach the file "huge_cover.jpg" to "Graphic"
    And I press "Create Event"
    Then I should see "Graphic must be smaller than 5 MB"
    And no event should have been created
