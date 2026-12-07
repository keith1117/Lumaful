@wip @check_in @account_flow
Feature: Event check-in
  As an event host
  I want to check in arriving attendees efficiently
  So that I can keep an accurate attendance record

  Background:
    Given "host@sample.test" owns the event "Campus Social"
    And the event "Campus Social" has these Going RSVPs:
      | name      | email            |
      | Alex Kim  | alex@campus.test     |
      | Alex Kim  | alex.two@campus.test |
      | Sam Lee   | sam@campus.test      |
    And "other.host@sample.test" owns the event "Other Event"
    And the event "Other Event" has these Going RSVPs:
      | name       | email             |
      | Other Alex | other@campus.test     |

  # Story 1: Find an expected attendee

  @happy
  Scenario: The owner sees the event roster and initial attendance count
    Given I am signed in as the host "host@sample.test"
    When I open check-in for "Campus Social"
    Then the check-in list should contain exactly these emails:
      | email            |
      | alex@campus.test     |
      | alex.two@campus.test |
      | sam@campus.test      |
    And "alex@campus.test" should show RSVP state "Going" and check-in status "Not checked in"
    And the displayed checked-in count should be 0

  @happy
  Scenario Outline: Search by full or partial name or email
    Given I am signed in as the host "host@sample.test"
    When I open check-in for "Campus Social"
    And I search the attendee list for "<query>"
    Then the check-in list should contain exactly these emails:
      | email       |
      | sam@campus.test |

    Examples:
      | query       |
      | Sam Lee     |
      | Sam         |
      | sam@campus.test |
      | sam@        |

  @sad
  Scenario: No matching attendee is found
    Given I am signed in as the host "host@sample.test"
    When I open check-in for "Campus Social"
    And I search the attendee list for "Nobody Here"
    Then I see "No matching attendees"
    And the event "Campus Social" should have 0 checked-in attendees

  @edge
  Scenario: Distinguish duplicate names and restore the full list
    Given I am signed in as the host "host@sample.test"
    When I open check-in for "Campus Social"
    And I search the attendee list for "Alex"
    Then the check-in list should contain exactly these emails:
      | email            |
      | alex@campus.test     |
      | alex.two@campus.test |
    When I search the attendee list for ""
    Then the check-in list should contain exactly these emails:
      | email            |
      | alex@campus.test     |
      | alex.two@campus.test |
      | sam@campus.test      |

  # Story 2: Record an attendee's arrival

  @happy
  Scenario: Record arrivals without leaving the check-in page
    Given I am signed in as the host "host@sample.test"
    When I open check-in for "Campus Social"
    And I check in "alex@campus.test"
    Then "alex@campus.test" should show RSVP state "Going" and check-in status "Checked in"
    And "alex@campus.test" should have a recorded arrival time for "Campus Social"
    And the displayed checked-in count should be 1
    And I should remain on check-in for "Campus Social"
    When I check in "sam@campus.test"
    Then the displayed checked-in count should be 2
    And the event "Campus Social" should have 2 checked-in attendees

  @sad
  Scenario Outline: Refuse check-in for an ineligible RSVP
    Given I am signed in as the host "host@sample.test"
    And "alex@campus.test" has RSVP eligibility "<state>" for "Campus Social"
    When I submit a check-in request for "alex@campus.test" to "Campus Social"
    Then I see "Attendee is not eligible for check-in"
    And the event "Campus Social" should have 0 checked-in attendees

    Examples:
      | state            |
      | Maybe            |
      | Can't Go         |
      | waitlisted       |
      | pending approval |

  @edge
  Scenario: Resubmitting check-in preserves the original arrival and count
    Given I am signed in as the host "host@sample.test"
    When I open check-in for "Campus Social"
    And I check in "alex@campus.test"
    And I remember the arrival time of "alex@campus.test" at "Campus Social"
    And I submit a check-in request for "alex@campus.test" to "Campus Social"
    Then the arrival time of "alex@campus.test" at "Campus Social" should be unchanged
    And the event "Campus Social" should have 1 checked-in attendees
    When I open check-in for "Campus Social"
    Then the displayed checked-in count should be 1

  @sad
  Scenario: A failed save does not display a successful check-in
    Given I am signed in as the host "host@sample.test"
    And saving check-in for "alex@campus.test" at "Campus Social" will fail
    When I open check-in for "Campus Social"
    And I check in "alex@campus.test"
    Then I see "Unable to check in attendee"
    And "alex@campus.test" should show RSVP state "Going" and check-in status "Not checked in"
    And the displayed checked-in count should be 0
    And the event "Campus Social" should have 0 checked-in attendees

  # Story 3: Protect event attendance records

  @happy
  Scenario: The owner can open check-in and record an arrival for their own event
    Given I am signed in as the host "host@sample.test"
    When I open check-in for "Campus Social"
    Then I do not see "Access denied"
    When I check in "sam@campus.test"
    Then "sam@campus.test" should show RSVP state "Going" and check-in status "Checked in"
    And the event "Campus Social" should have 1 checked-in attendees

  @sad
  Scenario: An unauthenticated visitor cannot read the roster
    When I open check-in for "Campus Social"
    Then I should be on the sign-in page
    And the response should not expose the attendee list

  @sad
  Scenario: An unauthenticated visitor cannot submit a check-in
    When I submit a check-in request for "alex@campus.test" to "Campus Social"
    Then I should be on the sign-in page
    And the event "Campus Social" should have 0 checked-in attendees

  @sad
  Scenario: A signed-in attendee cannot view the host's check-in page
    Given I am signed in as the attendee "alex@campus.test"
    When I open check-in for "Campus Social"
    Then I see "Access denied"
    And the response should not expose the attendee list

  @sad
  Scenario: A signed-in attendee cannot submit a check-in
    Given I am signed in as the attendee "alex@campus.test"
    When I submit a check-in request for "sam@campus.test" to "Campus Social"
    Then I see "Access denied"
    And the event "Campus Social" should have 0 checked-in attendees

  @edge
  Scenario: Hosting another event does not grant access to this roster
    Given "other.host@sample.test" is attending "Campus Social"
    And I am signed in as the host "other.host@sample.test"
    When I open check-in for "Other Event"
    Then the displayed checked-in count should be 0
    When I open check-in for "Campus Social"
    Then I see "Access denied"
    And the response should not expose the attendee list
    When I submit a check-in request for "alex@campus.test" to "Campus Social"
    Then I see "Access denied"
    And the event "Campus Social" should have 0 checked-in attendees

  @edge
  Scenario: Reject a different event's RSVP identifier
    Given I am signed in as the host "host@sample.test"
    When I submit the RSVP for "other@campus.test" from "Other Event" to check-in for "Campus Social"
    Then I see "Attendee not found for this event"
    And the event "Campus Social" should have 0 checked-in attendees
    And the event "Other Event" should have 0 checked-in attendees

  @edge @concurrent_check_in @no-database-cleaner
  Scenario: Concurrent duplicate check-ins preserve the original arrival
    Given I am signed in as the host "host@sample.test"
    When I open check-in for "Campus Social"
    And I check in "alex@campus.test"
    And I remember the arrival time of "alex@campus.test" at "Campus Social"
    And the host "host@sample.test" submits two simultaneous check-ins for "alex@campus.test" to "Campus Social"
    Then the arrival time of "alex@campus.test" at "Campus Social" should be unchanged
    And the event "Campus Social" should have 1 checked-in attendees
