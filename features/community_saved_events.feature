@community_saved_events
Feature: Saved Events
  As a member who is signed in
  I want to save events and manage my saved list
  So that I can decide which events to attend

  Background:
    Given the current time is "April 1, 2027 at 12:00 PM" in New York

  Rule: Members can save events they can view

    @happy @se_ac_01
    Scenario: Save a public event from its details page
      Given I am signed in to my Lumaful account as "UserA"
      And there is a public Lumaful event called "Campus Game Night"
      When I save "Campus Game Night" from its details page
      Then the page should show "Event saved."
      When I open my Saved Events list
      Then it should show "Campus Game Night" exactly once

    @sad @se_ac_02
    Scenario: A visitor must sign in before saving an event
      Given I am visiting without signing in
      And there is a public Lumaful event called "Campus Game Night"
      When I try to save "Campus Game Night"
      Then I should be on the login page
      And the request should create no saved entry for "Campus Game Night"

    @sad @se_ac_03
    Scenario: Deny a save for an event the member cannot view
      Given I am signed in to my Lumaful account as "UserA"
      And I cannot view the school community event "Film Club Screening"
      When I request to save "Film Club Screening"
      Then the response status should be 403
      And the response should show no restricted event details
      And the request should create no saved entry for "Film Club Screening"

    @edge @se_ac_04
    Scenario: The same member can save an event only once
      Given I am signed in to my Lumaful account as "UserA"
      And I have saved the public event "Campus Game Night"
      When I request to save "Campus Game Night" again
      And I open my Saved Events list
      Then it should show "Campus Game Night" exactly once
      And my original save for "Campus Game Night" should still be the only saved record

    @edge @se_ac_04
    Scenario: Two members can save the same event
      Given "UserA" has saved the public event "Campus Game Night"
      And I am signed in to my Lumaful account as "UserB"
      When I save "Campus Game Night" from its details page
      And I open my Saved Events list
      Then it should show "Campus Game Night" exactly once
      When I sign in as "UserA" and open my Saved Events list
      Then it should show "Campus Game Night" exactly once

    @edge @se_ac_05
    Scenario Outline: The <action> action leaves attendance alone
      Given I am signed in to my Lumaful account as "UserA"
      And my RSVP for the public event "Campus Game Night" is "Going"
      And "Campus Game Night" has 4 open spots
      And my Saved Events list <starting list> "Campus Game Night"
      When I <action> "Campus Game Night" <from>
      Then my save for "Campus Game Night" should be "<saved state>"
      And my RSVP for "Campus Game Night" should still be "Going"
      And "Campus Game Night" should still have 4 open spots

      Examples: Saving an event
        | starting list    | action | from                      | saved state |
        | does not include | save   | from its details page     | saved       |

      @wip
      Examples: Removing a saved event
        | starting list    | action | from                      | saved state |
        | includes         | remove | from my Saved Events list | removed     |

    @edge @se_ac_05
    Scenario: Saving an event does not sign the member up
      Given I am signed in to my Lumaful account as "UserA"
      And I have no RSVP for the public event "Campus Game Night"
      And "Campus Game Night" has 4 open spots
      When I save "Campus Game Night" from its details page
      Then I should still have no RSVP for "Campus Game Night"
      And "Campus Game Night" should still have 4 open spots
      And the guest list for "Campus Game Night" should not show "UserA"

  @wip
  Rule: The saved list shows only the member's own events that they can still view

    @happy @se_ac_06
    Scenario: Show current details for the member's saves
      Given I am signed in to my Lumaful account as "UserA"
      And I have saved the public event "Campus Game Night"
      And "Campus Game Night" starts on "April 8, 2027 at 6:00 PM" at "Room 204"
      And only "UserB" has saved the public event "Poetry Reading"
      When I open my Saved Events list
      Then it should show "Campus Game Night" with "April 8, 2027 at 6:00 PM" and "Room 204"
      And it should not show "Poetry Reading"
      When I follow the saved link for "Campus Game Night"
      Then I should see the details page for "Campus Game Night"

    @happy @se_ac_07
    Scenario: A saved event remains on the list between visits
      Given I am signed in to my Lumaful account as "UserA"
      And I have saved the public event "Campus Game Night"
      When I open my Saved Events list
      Then it should show "Campus Game Night" exactly once
      When I reload my Saved Events list
      Then it should show "Campus Game Night" exactly once
      When I leave and open my Saved Events list again
      Then it should show "Campus Game Night" exactly once

    @edge @se_ac_08
    Scenario Outline: Show an empty list when I have <saved events>
      Given I am signed in to my Lumaful account as "UserA"
      And I have <saved events>
      When I open my Saved Events list
      Then the page should show "No saved events yet."
      And I should see a link to browse events

      Examples:
        | saved events                       |
        | no saved events                    |
        | only saves for events I cannot view |

    @sad @se_ac_09
    Scenario: A former community member cannot see the saved event
      Given I am signed in to my Lumaful account as "UserA"
      And I have saved the school community event "Film Club Screening" as a member of its community
      And I am no longer a member of the community for that save
      When I open my Saved Events list
      Then it should show no title, time, location, or details link for "Film Club Screening"
      When I open the details URL for "Film Club Screening" directly
      Then the response status should be 403
      And the response should show no restricted event details

    @edge @se_ac_18
    Scenario: Regaining access brings back the original save
      Given I am signed in to my Lumaful account as "UserA"
      And I have saved the school community event "Film Club Screening" as a member of its community
      When I open my Saved Events list
      Then it should show "Film Club Screening" exactly once
      When I leave that community and open my Saved Events list
      Then it should show no title, time, location, or details link for "Film Club Screening"
      And my original save for "Film Club Screening" should still be the only saved record
      And my school verification should still be valid
      When I join the community again and open my Saved Events list
      Then it should show "Film Club Screening" exactly once
      And my original save for "Film Club Screening" should still be the only saved record

  @wip
  Rule: Members can remove only their own saves

    @happy @se_ac_10 @se_ac_11
    Scenario: Remove one entry and keep the rest
      Given I am signed in to my Lumaful account as "UserA"
      And I have saved the public events "Campus Game Night" and "Poetry Reading"
      When I remove "Campus Game Night" from my Saved Events list
      Then the page should show "Event removed from saved events."
      And the list should show only "Poetry Reading"
      When I reload my Saved Events list
      Then the list should still show only "Poetry Reading"
      When I leave and open my Saved Events list again
      Then the list should still show only "Poetry Reading"
      When I save "Campus Game Night" from its details page
      And I open my Saved Events list
      Then it should show "Campus Game Night" exactly once
      And it should still show "Poetry Reading"

    @edge @se_ac_12
    Scenario: Removing the last visible entry shows the empty state
      Given I am signed in to my Lumaful account as "UserA"
      And my only visible saved event is "Campus Game Night"
      When I remove "Campus Game Night" from my Saved Events list
      Then the page should show "No saved events yet."

    @sad @se_ac_13
    Scenario: Another account cannot remove a member's save
      Given "UserB" has saved the public event "Campus Game Night"
      And I am signed in to my Lumaful account as "UserA"
      When I request to remove UserB's saved entry for "Campus Game Night"
      Then the response status should be 403
      And the response should show no details about UserB's saved entry
      When I sign in as "UserB" and open my Saved Events list
      Then it should show "Campus Game Night" exactly once

  @wip
  Rule: The saved list follows changes to an event

    @happy @se_ac_14
    Scenario: Show the host's new title, start time, and location
      Given I am signed in to my Lumaful account as "UserA"
      And I have saved the public event "Campus Game Night"
      And its title, start time, and location have been updated by its host
        | Detail    | Previous                     | Current                      |
        | Title     | Campus Game Night            | Campus Board Game Night      |
        | Starts at | April 8, 2027 at 6:00 PM      | April 9, 2027 at 7:00 PM      |
        | Location  | Room 204                     | Room 310                     |
      When I open my Saved Events list
      Then the original entry should show "Campus Board Game Night" with "April 9, 2027 at 7:00 PM" and "Room 310"
      And the original entry should show none of the previous details

    @edge @se_ac_15
    Scenario: A canceled event stays saved with a working details link
      Given I am signed in to my Lumaful account as "UserA"
      And I have saved the public event "Campus Game Night"
      And its host canceled it before its scheduled end time
      When I open my Saved Events list
      Then "Campus Game Night" should have the label "Canceled"
      When I follow the saved link for "Campus Game Night"
      Then I should see the canceled event page for "Campus Game Night"

    @edge @se_ac_16
    Scenario Outline: An event with status "<event status>" shows "<label>" after its scheduled end
      Given I am signed in to my Lumaful account as "UserA"
      And I saved the public event "Campus Game Night" before its scheduled end
      And its scheduled end was "April 8, 2027 at 8:00 PM"
      And its current status is "<event status>"
      And the current time is "April 8, 2027 at 8:01 PM" in the event's time zone
      When I open my Saved Events list
      Then "Campus Game Night" should have the label "<label>"
      And it should not have the label "<other label>"

      Examples:
        | event status | label    | other label |
        | published    | Ended    | Canceled    |
        | canceled     | Canceled | Ended       |

    @sad @se_ac_17 @allow-rescue
    Scenario: A deleted event disappears from the list and its old link returns 404
      Given I am signed in to my Lumaful account as "UserA"
      And I have saved the public events "Campus Game Night" and "Poetry Reading"
      And the event "Campus Game Night" was permanently deleted by an authorized process
      When I open my Saved Events list
      Then it should show only "Poetry Reading"
      And it should not link to the old details page for "Campus Game Night"
      When I open the old event details URL
      Then the response status should be 404
