@wip @community_school_verification
Feature: School Verification and Community Access
  As a student with a Lumaful account
  I want to verify my school email and manage my school community memberships
  So that I can see campus events I have permission to view

  Verification emails are captured in the Rails test mailbox.

  Rule: A student verifies their school using a link sent to an approved address

    @happy @sv_ac_01 @sv_ac_04
    Scenario Outline: Send one verification email to "<address>"
      Given I am signed in to my Lumaful account as "UserA"
      And my school is unverified
      And "campus.test" is an approved domain for "Example University"
      When I request a school verification link for "<address>"
      Then the school settings page should confirm that the email was sent
      And exactly one verification email with a link that expires should go to "<address>", ignoring case in the domain
      And my school should still be unverified

      Examples:
        | address       |
        | usera@campus.test  |
        | usera@CAMPUS.TEST  |

    @happy @sv_ac_02 @sv_ac_20
    Scenario: The student who requested the link can confirm it
      Given I am signed in as "UserA" with a new account registered with "usera@campus.test"
      And I received a valid verification link for my "Example University" email
      And I already have an RSVP for the public event "Campus Game Night"
      When I open my school settings
      Then they should show that my school is unverified
      When I open my verification link before it expires
      Then I should be on the school confirmation page
      And my school should still be unverified
      When I confirm from the verification page
      Then the page should show "School email verified."
      And my school settings should show "Example University" as verified after I reload them
      And my role should still be "User"
      And I should not have joined any school communities
      And my RSVP for "Campus Game Night" should be unchanged

    @sad @sv_ac_03
    Scenario Outline: Reject confirmation <link condition>
      Given I am signed in to my Lumaful account as "UserA"
      And I have a pending school verification request and an existing community membership
      When I try to confirm my verification link <link condition>
      Then I should be told I can request a new link
      And my school verification and community memberships should be unchanged

      Examples:
        | link condition                |
        | after its token is changed    |
        | after it expires              |

    @edge @sv_ac_03
    Scenario: A link stops working at its expiration time
      Given I am signed in to my Lumaful account as "UserA"
      And I have a pending school verification request and an existing community membership
      When I try to confirm my verification link exactly when it expires
      Then I should be told I can request a new link
      And my school verification and community memberships should be unchanged

    @sad @sv_ac_04
    Scenario Outline: Reject the school email address "<address>"
      Given I am signed in to my Lumaful account as "UserA"
      And the only approved school domain is "campus.test"
      When I request a school verification link for "<address>"
      Then I should see a validation message for the school email
      And no verification email should be sent
      And my school verification should be unchanged

      Examples:
        | address               |
        | usera@                 |
        | usera@example.com      |
        | usera@campus.test.invalid  |

    @sad @sv_ac_05
    Scenario: A different account cannot confirm a student's link
      Given "UserA" has a valid pending link for their school email
      And I am signed in to my Lumaful account as "UserB"
      When I try to confirm the verification link issued to "UserA"
      Then I should see a general message that the link is invalid
      And the school verification and memberships of both accounts should be unchanged

    @sad @sv_ac_05
    Scenario: A link for an old email cannot confirm a new request
      Given I am signed in to my Lumaful account as "UserA"
      And I have an unused verification link for "usera@campus.test"
      And I requested a new verification link for "usera.study@campus.test"
      When I try to confirm the link for the old address
      Then I should see a general message that the link is invalid
      And my school verification and memberships should be unchanged

  Rule: Students can manage their own memberships for schools they have verified

    @happy @sv_ac_06 @sv_ac_10
    Scenario: Join a community for the verified school
      Given I am signed in as "UserA" and verified for "Example University"
      And "Example University Film Club" is a community for students verified for "Example University"
      And "UserB" has an active membership in "West Film Club"
      When I find "Example University Film Club" in the list of communities I can join
      And I join "Example University Film Club"
      Then I should see confirmation that I joined "Example University Film Club"
      When I reload my joined communities
      Then my list should show "Example University Film Club" exactly once
      And my list should not show "West Film Club"

    @sad @sv_ac_07
    Scenario Outline: Reject a join when the student's school status is "<school status>"
      Given I am signed in as "UserA" and my school status is "<school status>"
      And "Example University Film Club" is a community for students verified for "Example University"
      When I request to join "Example University Film Club"
      Then the response status should be 403
      And I should see an explanation of the school requirement
      And the request should create no membership for me in "Example University Film Club"
      When I open my joined communities
      Then my list should not contain "Example University Film Club"

      Examples:
        | school status                 |
        | unverified                    |
        | verified for Example College |

    @edge @sv_ac_08 @sv_ac_09 @sv_ac_10
    Scenario: Join twice, leave, and rejoin a community
      Given I am signed in as "UserA" and verified for "Example University"
      And "UserB" is verified for "Example University"
      And "UserA" and "UserB" each have an active membership in "Example University Film Club"
      When I request to join "Example University Film Club" again
      And I open my joined communities
      Then my list should show "Example University Film Club" exactly once
      When I leave "Example University Film Club"
      Then I should see confirmation that I left "Example University Film Club"
      When I reload my joined communities
      Then my list should not contain "Example University Film Club"
      And my school settings should still show "Example University" as verified
      And "UserB" should still see "Example University Film Club" in their joined communities
      When I join "Example University Film Club" again
      Then my list should show "Example University Film Club" exactly once
      And "UserB" should still see "Example University Film Club" in their joined communities

  Rule: A school community event requires a matching school and active membership

    @happy @sv_ac_11 @sv_ac_15
    Scenario: A verified community member can discover and open a restricted event
      Given the current time is "April 1, 2027 at 12:00 PM" in New York
      And I am signed in as "UserA" and verified for "Example University"
      And I am an active member of "Example University Film Club"
      And "Example University Film Club" has the restricted event "Film Club Screening" with these details
        | Starts at   | April 8, 2027 at 6:00 PM         |
        | Location    | Screening Room                   |
        | Description | A campus film and discussion     |
      When I open the event list
      Then the page should show "Film Club Screening" in the results
      When I request the JSON event list
      Then the results should include "Film Club Screening"
      When I open the details for "Film Club Screening"
      Then I should see these event details
        | Title       | Film Club Screening              |
        | Starts at   | April 8, 2027 at 6:00 PM         |
        | Location    | Screening Room                   |
        | Description | A campus film and discussion     |

    @sad @sv_ac_12 @sv_ac_15
    Scenario Outline: Deny a restricted event when access is "<access>"
      Given I am signed in as "UserA" and my access to "Example University Film Club" is "<access>"
      And "Film Club Screening" is restricted to "Example University Film Club"
      And there is a public Lumaful event called "Campus Game Night"
      When I open the details URL for "Film Club Screening" directly
      Then the response status should be 403
      And the response should show no restricted event details
      When I open the event list and request its JSON response
      Then both results should show "Campus Game Night"
      And neither result should show "Film Club Screening"

      Examples:
        | access                                        |
        | verified for Example University but no active membership     |
        | existing membership but no verified school    |
        | verified for another school with a membership |

    @sad @sv_ac_13
    Scenario: A visitor must sign in before viewing a restricted event page
      Given I am visiting without signing in
      And "Film Club Screening" is restricted to "Example University Film Club"
      When I open the details URL for "Film Club Screening" directly
      Then I should be on the login page
      And the response should show no restricted event details

    @sad @sv_ac_13
    Scenario: A protected event API request requires an authenticated account
      Given I am visiting without signing in
      And "Film Club Screening" is restricted to "Example University Film Club"
      When I request the details of "Film Club Screening" from the events API
      Then the response status should be 401
      And the response should show no restricted event details

    @edge @sv_ac_14
    Scenario: Leaving a community removes access until the student rejoins
      Given I am signed in as "UserA" and verified for "Example University"
      And I can view "Film Club Screening" as a member of "Example University Film Club"
      When I leave "Example University Film Club"
      And I open the details URL for "Film Club Screening" directly
      Then the response status should be 403
      And my school settings should still show "Example University" as verified
      When I join "Example University Film Club" again and open "Film Club Screening"
      Then I should see the details page for "Film Club Screening"

  Rule: Students can replace a link and finish verification later

    @happy @sv_ac_16 @sv_ac_20
    Scenario: Finish school verification using a replacement link
      Given I am signed in as "UserA" with a new account registered with "usera@campus.test"
      And "campus.test" is an approved domain for "Example University"
      When I request a school verification link for "usera@campus.test"
      Then I should receive one email with my verification link
      When I request another verification link for "usera@campus.test"
      Then the school settings page should confirm that the email was sent
      When I confirm with the new link before it expires
      Then the page should show "School email verified."
      And my school settings should show "Example University" as verified after I reload them

    @edge @sv_ac_16
    Scenario: A new request for the same address replaces the old link
      Given I am signed in to my Lumaful account as "UserA"
      And I have a valid verification link for "usera@campus.test"
      And I am allowed to make another request
      When I request another verification link for "usera@campus.test"
      And I try to confirm with the first link
      Then I should see that the first link is no longer usable
      And my school should still be unverified
      When I confirm with the new link before it expires
      Then the page should show "School email verified."
      And my school settings should show "Example University" as verified after I reload them

    @sad @sv_ac_17
    Scenario: A verification link can be confirmed only once
      Given I am signed in to my Lumaful account as "UserA"
      And I already used my verification link to confirm my school
      When I try to confirm my school with the same link again
      Then I should see that the link is no longer usable
      And my saved verification time and community memberships should be unchanged

    @edge @sv_ac_18
    Scenario: Continue with a valid link after signing in
      Given "UserA" received a valid link for their school email
      And I am visiting without signing in
      When I open the link issued to "UserA"
      Then I should be on the login page
      When I sign in as "UserA" before the link expires
      Then I should be on the school confirmation page
      And my school should still be unverified
      When I confirm from the verification page
      Then the page should show "School email verified."

    @edge @sv_ac_19
    Scenario: The request limit protects a link that is still valid
      Given I am signed in to my Lumaful account as "UserA"
      And I have reached the configured request limit
      And my last verification link is still valid
      When I try to request another verification link through the API
      Then the response status should be 429
      And I should be told to try again later
      And no additional verification email should be sent
      When I confirm with the last permitted link before it expires
      Then the page should show "School email verified."

    @edge @sv_ac_19
    Scenario: The school settings page explains when the request limit is reached
      Given I am signed in to my Lumaful account as "UserA"
      And I have reached the configured request limit
      And my last verification link is still valid
      When I request another link from my school settings
      Then I should be told to try again later
      And no additional verification email should be sent
      When I confirm with the last permitted link before it expires
      Then the page should show "School email verified."
