@event_rsvps
Feature: Event registration and RSVPs
  As an attendee
  I want to RSVP to events and see who else is going
  So that the host knows whether to expect me and I know who I might meet

  An RSVP is Going, Maybe or Can't Go. Each user has at most one RSVP per
  event, which they can change until the event starts.

  Background:
    Given "host@example.com" has created a public event "Board Game Night"

  # ---------------------------------------------------------------------------
  # Stories 1 and 2: RSVP to an event and change my RSVP
  # ---------------------------------------------------------------------------

  @happy
  Scenario: Signed-in user RSVPs as going
    Given I am signed in as "alex@example.com"
    When I go to the event page for "Board Game Night"
    And I press "Going"
    Then I should see "You're going!"
    And I should see "Your RSVP: Going"
    And the "Going" button should be highlighted
    And I should see "1 Going"

  @happy @edge
  Scenario: Attendee changes their RSVP instead of adding a second one
    Given I am signed in as "alex@example.com"
    And I have RSVPed "Going" to "Board Game Night"
    When I go to the event page for "Board Game Night"
    And I press "Can't Go"
    Then I should see "Your RSVP was updated."
    And I should see "Your RSVP: Can't Go"
    And I should see "0 Going"
    When I press "Maybe"
    Then I should see "Your RSVP: Maybe"
    And I should have 1 RSVP for "Board Game Night"

  @sad @edge
  Scenario: A visitor must sign in before RSVPing
    When I go to the event page for "Board Game Night"
    And I press "Going"
    Then I should be asked to sign in
    And I should see "You need to sign in to RSVP."
    And no RSVPs should exist for "Board Game Night"

  @edge
  Scenario: The host does not see RSVP buttons on their own event
    Given I am signed in as "host@example.com"
    When I go to the event page for "Board Game Night"
    Then I should see "0 Going · 0 Maybe"
    And I should not see the RSVP buttons

  @sad
  Scenario: RSVPs cannot be changed on a canceled event
    Given I am signed in as "alex@example.com"
    And I have RSVPed "Going" to "Board Game Night"
    And the event "Board Game Night" has been canceled
    When I go to the event page for "Board Game Night"
    Then I should see "This event was canceled."
    And the RSVP buttons should be disabled

  @edge
  Scenario: RSVPs close once the event has started
    Given "host@example.com" has created a public event "Morning Run" that started 1 hour ago
    And I am signed in as "alex@example.com"
    When I go to the event page for "Morning Run"
    Then I should not see the RSVP buttons
    When I send a "Going" RSVP request for "Morning Run"
    Then I should see "RSVPs are closed for this event."
    And I should have 0 RSVPs for "Morning Run"

  # ---------------------------------------------------------------------------
  # Story 3: See who else is going
  # ---------------------------------------------------------------------------

  @happy
  Scenario: Signed-in users see who is going
    Given "alice@example.com" has RSVPed "Going" to "Board Game Night"
    And "bob@example.com" has RSVPed "Going" to "Board Game Night"
    And "carol@example.com" has RSVPed "Maybe" to "Board Game Night"
    And "dave@example.com" has RSVPed "Can't Go" to "Board Game Night"
    And I am signed in as "alex@example.com"
    When I go to the event page for "Board Game Night"
    Then I should see "2 Going · 1 Maybe"
    And I should see "Alice"
    And I should see "Bob"
    And I should not see "Carol"
    And I should not see "Dave"

  @sad
  Scenario: Visitors see counts without attendee names
    Given "alice@example.com" has RSVPed "Going" to "Board Game Night"
    And "bob@example.com" has RSVPed "Going" to "Board Game Night"
    And "carol@example.com" has RSVPed "Maybe" to "Board Game Night"
    When I go to the event page for "Board Game Night"
    Then I should see "2 Going · 1 Maybe"
    And I should not see "Alice"
    And I should not see "Bob"
    And I should not see "Carol"
    And I should see "Sign in to see who's going"

  @edge
  Scenario: The guest list shows the empty state when nobody is Going
    Given "carol@example.com" has RSVPed "Maybe" to "Board Game Night"
    And I am signed in as "alex@example.com"
    When I go to the event page for "Board Game Night"
    Then I should see "0 Going · 1 Maybe"
    And I should see "No one has RSVPed yet. Be the first!"
    And I should not see "Carol"

  # ---------------------------------------------------------------------------
  # Story 4: RSVP only to events I'm allowed to attend
  # ---------------------------------------------------------------------------

  # School-only events belong to a school community, and only school-verified
  # members of that community can open them (see school verification).
  Scenario Outline: Only verified members of the event's school community can RSVP to a school-only event
    Given "host@example.com" has created a school-only event "Example University Mixer" for "Example University"
    And I am signed in as "alex@example.com"
    And I am <verification>
    When I send a "Going" RSVP request for "Example University Mixer"
    Then I should see "<message>"
    And I should have <count> RSVPs for "Example University Mixer"

    @sad
    Examples: Not verified
      | verification        | message                                         | count |
      | not school-verified | Verify your school email to RSVP to this event. | 0     |

    @happy
    Examples: Verified at the event's school
      | verification                                    | message       | count |
      | school-verified at "Example University" and in its community | You're going! | 1     |

    @edge
    Examples: Verified at a different school
      | verification                  | message                                         | count |
      | school-verified at "Columbia" | Verify your school email to RSVP to this event. | 0     |

  @sad
  Scenario: A user without access cannot RSVP to a private event
    Given "host@example.com" has created a private event "Secret Dinner"
    And I am signed in as "alex@example.com"
    When I send a "Going" RSVP request for "Secret Dinner"
    Then I should get a "forbidden" response
    And I should have 0 RSVPs for "Secret Dinner"
