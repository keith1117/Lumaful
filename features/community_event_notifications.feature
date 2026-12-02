@wip @community_event_notifications
Feature: Event Reminders and Notifications
  As a Lumaful attendee
  I want to receive updates through the channels I choose
  So that I can keep track of my plans and arrive on time

  Email and SMS scenarios use the test mailbox and a simulated Twilio service.

  Rule: The app uses the member's current notification preferences

    @happy @en_ac_01
    Scenario Outline: New members on the "<plan>" plan see the default settings
      Given I am signed in as "UserA" on the "<plan>" plan
      And I have no saved notification preferences
      When I open my notification preferences
      Then notifications in the app should be on
      And email and SMS should be off
      And event reminders should be on

      Examples:
        | plan    |
        | Free    |
        | Premium |

    @happy @en_ac_01 @en_ac_02
    Scenario: Save two delivery channels and turn off reminders
      Given I am signed in as "UserA" with a valid email address and phone number
      When I choose only email and SMS in my notification preferences
      And I give consent to receive SMS
      And I turn reminders off and save the settings
      Then I should see that my notification preferences were saved
      When I reload my notification preferences
      Then email and SMS should be on
      And notifications in the app and event reminders should be off

    @sad @en_ac_02
    Scenario Outline: Reject "<channel>" with "<problem>"
      Given I am signed in as "UserA" with only notifications in the app enabled
      And my settings for "<channel>" have "<problem>"
      When I try to enable "<channel>" in my notification preferences
      Then I should see a validation message for "<channel>"
      When I reload my notification preferences
      Then notifications in the app should still be my only delivery channel

      Examples:
        | channel | problem                |
        | email   | no email address       |
        | email   | an invalid address     |
        | SMS     | no phone number        |
        | SMS     | an invalid number      |
        | SMS     | no consent to send SMS |

    @sad @en_ac_03
    Scenario Outline: Keep the old settings after submitting "<invalid setting>"
      Given I am signed in as "UserA" with only notifications in the app enabled
      And my reminders are on
      When I submit notification preferences with "<invalid setting>"
      Then I should see a validation message that explains "<invalid setting>"
      When I reload my notification preferences
      Then notifications in the app should still be my only delivery channel
      And event reminders should still be on

      Examples:
        | invalid setting             |
        | an unsupported channel     |
        | no selected channels        |
        | an invalid reminder setting |

    @sad @en_ac_04
    Scenario Outline: A member cannot update another account's preferences through "<entry point>"
      Given "UserA" uses only notifications in the app
      And "UserB" uses only email notifications
      And I am signed in to my Lumaful account as "UserA"
      When I submit a notification preference change for "UserB" through "<entry point>"
      Then the response status should be 403
      And the notification preferences of both accounts should be unchanged

      Examples:
        | entry point                              |
        | the notification preferences form        |
        | PATCH /api/v1/me/notification_preference |

    @edge @en_ac_05
    Scenario: A queued event update uses the attendee's new channel choice
      Given I am signed in as "UserA" with confirmed attendance for "Campus Game Night"
      And I use only email and have a valid phone number
      And an update for "Campus Game Night" is waiting to be sent to me
      When I give consent to receive SMS and switch my delivery channel from email to SMS
      And I save my notification preferences
      And the app processes the waiting update
      Then I should get the event update by SMS
      And no email about that update should be sent to me

    @edge @en_ac_05 @en_ac_13
    Scenario: Turning off reminders leaves other event messages on
      Given I am signed in as "UserA" with confirmed attendance for "Campus Game Night"
      And I use email for notifications and have reminders on
      And a reminder for "Campus Game Night" is waiting to be sent
      When I turn off reminders and save my notification preferences
      And the app processes the due reminder
      Then I should get no reminder for "Campus Game Night"
      When the host changes the location of "Campus Game Night"
      And my RSVP for "Campus Art Walk" becomes confirmed
      And the app sends the new notifications
      Then I should get a location update for "Campus Game Night" by email
      And I should get a registration confirmation for "Campus Art Walk" by email

  Rule: Confirmed attendees get automatic messages for RSVP and event changes

    @happy @en_ac_06
    Scenario: Send a registration confirmation to the attendee whose RSVP is confirmed
      Given I am signed in as "UserA" with notifications in the app on
      And the public event "Campus Game Night" starts on "April 8, 2027 at 6:00 PM" at "Room 204"
      And the event can confirm my attendance immediately
      When I choose "Going" for "Campus Game Night"
      And the app sends the registration confirmation
      Then my Going RSVP for "Campus Game Night" should have "confirmed" admission
      And my notification history should have exactly one confirmation for "Campus Game Night"
      And the message should show "April 8, 2027 at 6:00 PM" and "Room 204"
      And I should have an unread alert in the app for the confirmation

    @edge @en_ac_06
    Scenario: Host approval confirms a pending RSVP and sends one notification
      Given I am signed in as "UserA" with notifications in the app on
      And my Going RSVP for "Campus Game Night" has "pending" admission
      When the app processes notifications for my RSVP in that state
      Then my history should still have no registration confirmation for "Campus Game Night"
      When the event host approves my pending RSVP
      And the app sends the registration confirmation
      Then my Going RSVP for "Campus Game Night" should have "confirmed" admission
      And I should get exactly one registration confirmation in the app for "Campus Game Night"

    @edge @en_ac_06
    Scenario: An open spot confirms a waitlisted RSVP and sends one notification
      Given I am signed in as "UserA" with notifications in the app on
      And my Going RSVP for "Campus Game Night" has "waitlisted" admission
      And "UserB" has the only confirmed spot for "Campus Game Night"
      When the app processes notifications for my RSVP in that state
      Then my history should still have no registration confirmation for "Campus Game Night"
      When "UserB" gives up their confirmed spot for "Campus Game Night"
      And the app sends the registration confirmation
      Then my Going RSVP for "Campus Game Night" should have "confirmed" admission
      And I should get exactly one registration confirmation in the app for "Campus Game Night"

    @happy @en_ac_07
    Scenario Outline: Tell a confirmed attendee when the event's "<changed detail>" changes
      Given I am signed in as "UserA" with confirmed attendance for "Campus Game Night"
      And I use notifications in the app
      When the host saves "<new value>" as the event's "<changed detail>"
      And the app sends the event update
      Then I should see an update for the event in my notification history
      And the update should identify the event and show the new "<changed detail>" as "<new value>"

      Examples:
        | changed detail | new value                  |
        | title          | Campus Board Game Night    |
        | start time     | April 9, 2027 at 7:00 PM    |
        | location       | Room 310                   |

    @edge @en_ac_08 @en_ac_13
    Scenario: Canceling an event notifies the attendees who qualified before cancellation
      Given "UserA" has confirmed attendance for "Film Club Screening" and uses notifications in the app
      And "UserB" withdrew from "Film Club Screening" before it was canceled
      And a reminder for "Film Club Screening" is waiting to be sent
      When the host cancels "Film Club Screening" and the event no longer accepts attendance
      And the app processes the cancellation notices and the due reminder
      Then "UserA" should have exactly one notification saying "Film Club Screening" was canceled
      And "UserB" should have no cancellation notice for "Film Club Screening"
      And neither member should get an event reminder for "Film Club Screening"

    @edge @en_ac_08 @en_ac_05
    Scenario: A cancellation notice honors a channel the attendee turns off before sending
      Given I am signed in as "UserA" with confirmed attendance for "Film Club Screening"
      And I use email and notifications in the app
      And the host has canceled "Film Club Screening" and its cancellation notice is waiting to be sent
      When I turn off email and save my notification preferences
      And the app sends the cancellation notice
      Then I should see the cancellation notice in the app
      And no email about the cancellation should be sent to me

    @edge @en_ac_08
    Scenario: A cancellation notice is skipped when the attendee loses event access
      Given "UserA" had confirmed attendance and access when the host canceled "Film Club Screening"
      And a cancellation notice is waiting to be sent to "UserA"
      And "UserA" no longer has access to "Film Club Screening"
      When the app processes the waiting cancellation notice
      Then no cancellation notice for "Film Club Screening" should be sent to "UserA"

    @sad @en_ac_09
    Scenario Outline: Send no update or reminder for participation state "<participation>"
      Given I am signed in as "UserA" with email and reminders on
      And my participation in the upcoming event "Campus Game Night" is "<participation>"
      When the host saves a location change for "Campus Game Night"
      And the app processes event updates and reminders at their due times
      Then I should get no event update for "Campus Game Night"
      And I should get no reminder for "Campus Game Night"

      Examples:
        | participation                |
        | saved the event with no RSVP |
        | pending approval             |
        | waitlisted                   |
        | Maybe                        |
        | Can't Go                     |
        | declined by the host         |

    @edge @en_ac_09
    Scenario Outline: Skip an ordinary update if I have <change>
      Given I am signed in as "UserA" with confirmed attendance for "Film Club Screening"
      And an ordinary update for "Film Club Screening" is waiting to be sent to me
      And I have <change> since the update was queued
      When the app processes the waiting update
      Then I should get no event update for "Film Club Screening"

      Examples:
        | change                   |
        | withdrawn my RSVP        |
        | left the event community |

    @edge @en_ac_10
    Scenario Outline: Processing the same "<change>" twice keeps one history entry
      Given "UserA" qualifies for a notification for a "<change>"
      When the app processes the notification for that change
      Then "UserA" should have exactly one history entry for that change
      When the app replays the notification work for that change
      Then "UserA" should still have only the original entry for that change

      Examples:
        | change                    |
        | confirmed RSVP transition |
        | saved event update        |
        | event cancellation        |

    @edge @en_ac_10
    Scenario: Saving without changes makes no new notice
      Given "UserA" has confirmed attendance and already received a location update for "Campus Game Night"
      When the host saves "Campus Game Night" again with the same details
      And the app checks for event updates
      Then "UserA" should still have only the original update
      When the host saves a different location and the app sends the update
      Then "UserA" should have a separate notice for the new location

  Rule: Reminders follow the event's current start time and the attendee's current eligibility

    @happy @en_ac_11
    Scenario: Send a reminder only when it is due
      Given I am signed in as "UserA" with confirmed attendance and reminders on
      And I use email and notifications in the app
      And "Campus Game Night" starts on "April 8, 2027 at 6:00 PM" in New York at "Room 204"
      When the reminder job runs a minute before the reminder is due
      Then I should get no reminder for "Campus Game Night"
      When the reminder job runs at "April 7, 2027 at 6:00 PM" in New York
      Then I should get a reminder for "Campus Game Night" by email and in the app
      And the reminder should show "April 8, 2027 at 6:00 PM" and "Room 204"

    @edge @en_ac_12
    Scenario: An RSVP confirmed at the reminder time still qualifies
      Given I am signed in as "UserA" with reminders on for "Campus Game Night"
      And I use email for notifications
      And my RSVP has not been confirmed yet
      When my RSVP is confirmed exactly when the reminder is due and before it is sent
      And the app processes the due reminder
      Then I should get exactly one email reminder for "Campus Game Night"
      And my history should have exactly one reminder for "Campus Game Night"

    @edge @en_ac_12
    Scenario: An RSVP confirmed after the reminder time gets only the confirmation
      Given I am signed in as "UserA" with reminders on for "Campus Game Night"
      And my RSVP has not been confirmed yet
      When my RSVP is confirmed one minute after the reminder was due
      And the app processes the waiting notifications
      Then I should get exactly one registration confirmation in the app for "Campus Game Night"
      And I should get no reminder for "Campus Game Night"

    @sad @en_ac_13
    Scenario Outline: Skip a reminder when <change>
      Given a reminder for "Film Club Screening" is due for "UserA" and has not been sent
      And "<change>" happens before the reminder can be sent
      When the app processes the queued reminder
      Then "UserA" should get no reminder for "Film Club Screening"

      Examples:
        | change                          |
        | UserA withdraws the RSVP          |
        | UserA loses access to the event   |
        | UserA turns reminders off         |
        | the host cancels the event       |
        | the event starts                 |

    @edge @en_ac_14
    Scenario: Moving an event later replaces the old reminder time
      Given "UserA" has confirmed attendance and reminders on for "Campus Game Night"
      And the event has a queued reminder for its original start time
      When the host moves the start time two days later
      And the app runs the old job when the old reminder was due
      Then "UserA" should get no reminder for "Campus Game Night" at the old time
      When the app processes reminders 24 hours before the new start time
      Then "UserA" should get exactly one reminder with the new start time

    @edge @en_ac_14
    Scenario: Moving an event earlier does not send a late reminder
      Given "UserA" has confirmed attendance and reminders on for "Campus Game Night"
      And the event has a queued reminder for its original start time
      When the host moves the start to 12 hours from now
      And the app processes the event update and any reminder jobs
      Then "UserA" should get an event update with the new start time
      And "UserA" should get no reminder for "Campus Game Night"

    @edge @en_ac_15
    Scenario: Running the same reminder again does not repeat a successful send
      Given "UserA" received the current reminder for "Campus Game Night" by email and SMS
      And "Campus Game Night" has not started
      When the app runs the job for that same reminder again
      Then "UserA" should still have exactly one reminder in history for "Campus Game Night"
      And no additional email or SMS should be sent for that reminder

  Rule: A member can review and mark only their own notifications

    @happy @en_ac_16
    Scenario: Show the member's notifications from newest to oldest
      Given I am signed in to my Lumaful account as "UserA"
      And I use only email and SMS for delivery
      And my notification history contains these messages
        | Message               | Channel | Created at                     |
        | Game Night Confirmed  | email   | April 5, 2027 at 9:00 AM       |
        | Art Walk Canceled     | SMS     | April 6, 2027 at 2:00 PM       |
      And "UserB" has a notification named "Poetry Reading Updated"
      When I open my notification history
      Then the page should show "Art Walk Canceled" before "Game Night Confirmed"
      And the page should not show "Poetry Reading Updated"
      And neither of my messages should appear as an alert in the app

    @edge @en_ac_16
    Scenario: Show a message when the member has no notifications
      Given I am signed in as "UserA" and my notification history is empty
      When I open my notification history
      Then the page should show "No notifications yet."

    @happy @en_ac_17
    Scenario: Show the notification details and the recorded delivery status
      Given I am signed in as "UserA" and can view "Campus Game Night"
      And I have an unread email notification with these details
        | Field           | Value                               |
        | Event           | Campus Game Night                   |
        | Message type    | Event update                        |
        | Message text    | The location changed to Room 310.   |
        | Time            | April 6, 2027 at 2:00 PM             |
        | Delivery status | Sent                                |
      When I open that notification
      Then the page should show "Campus Game Night" and the type "Event update"
      And the page should show "The location changed to Room 310." and "April 6, 2027 at 2:00 PM"
      And the delivery status for email should be "Sent"
      And the notification should be shown as unread

    @happy @edge @en_ac_18
    Scenario: Mark a notification as read and keep that state after a reload
      Given I am signed in as "UserA" with notifications in the app on
      And I have two unread notifications in the app
      When I mark one notification as read
      Then that notification should show as read
      And my unread indicator should show 1
      When I reload my notification history
      Then that notification should still show as read
      When I mark that notification as read again
      Then that notification should still show as read
      And my other notification should still be unread
      And my unread indicator should still show 1

    @sad @en_ac_19
    Scenario: A visitor must sign in to open notification history in the browser
      Given I am visiting without signing in
      When I open notification history in the browser
      Then I should be on the login page
      And no notification details should be shown

    @sad @en_ac_19
    Scenario Outline: Require a session to "<action>" through the API
      Given I am visiting without signing in
      And "UserB" has an unread notification for "Poetry Reading"
      When I try to "<action>" through the notifications API
      Then the response status should be 401
      And no notification details should be shown
      And UserB's notification should still be unread

      Examples:
        | action                          |
        | view notification history       |
        | open a notification             |
        | mark a notification as read     |

    @sad @en_ac_19
    Scenario Outline: A member cannot "<action>" another member's notification
      Given "UserB" has an unread notification for "Poetry Reading"
      And I am signed in to my Lumaful account as "UserA"
      When I request to "<action>" UserB's notification
      Then the response status should be 403
      And no details from UserB's notification should be shown
      And UserB's notification should still be unread

      Examples:
        | action       |
        | open         |
        | mark as read |

    @edge @en_ac_20
    Scenario: Hide restricted event details from a member who loses access
      Given I am signed in to my Lumaful account as "UserA"
      And I received an unread notification for a school community event I could view
      And I have since left the notification's event community
      When I open my notification history and the notification
      Then both pages should say the event details are unavailable
      And neither page should show the restricted title, location, message text, or event link
      When I mark the notification as read
      Then my notification should show as read

  Rule: Email and SMS delivery results are recorded for each channel

    @happy @en_ac_21
    Scenario: Show when Twilio accepts and delivers an SMS
      Given I am signed in as "UserA" with SMS on and a valid phone number
      And a registration confirmation for "Campus Game Night" is waiting to be sent to me
      And the simulated Twilio service will accept it and return a message ID
      When the app runs the SMS delivery job
      Then the simulated service should receive one message for my phone number
      And the SMS delivery should keep the returned message ID
      And my notification should show the SMS as submitted or sent
      When the app receives a verified delivery confirmation for that message ID
      Then my notification should show the SMS as delivered

    @happy @en_ac_22
    Scenario: The test mailbox receives the same event message shown in history
      Given I am signed in as "UserA" and use email at "usera@example.com"
      And I qualify for an update for "Campus Game Night"
      When the app sends the event update by email
      Then the test mailbox should have exactly one message for "usera@example.com" about that update
      And the email should show the same event and message information as my history entry
      And the delivery status for email should be "Sent"

    @sad @en_ac_23
    Scenario Outline: Keep the successful email result when the SMS provider <result>
      Given I am signed in as "UserA" and use email and SMS
      And my email update for "Campus Game Night" was sent
      When the simulated SMS provider <result> for the same update
      Then my history should still contain the update
      And its SMS status should show "Failed"
      And its email status should still show "Sent"

      Examples:
        | result                   |
        | rejects the message      |
        | reports delivery failed  |

    @happy @en_ac_24
    Scenario: A verified callback changes only the matching SMS delivery
      Given "UserA" and "UserB" each have an SMS delivery waiting for a result
      And "UserA" also has a successful email delivery for the same notification
      When the simulated Twilio service sends a verified delivery confirmation for UserA's SMS
      Then UserA's SMS status should show "Delivered"
      And UserB's SMS status and UserA's email status should be unchanged

    @sad @en_ac_24
    Scenario Outline: A callback with "<problem>" changes no delivery
      Given "UserA" has an SMS delivery waiting for a result
      When the app receives a simulated Twilio callback with "<problem>"
      Then UserA's SMS status should be unchanged
      And no delivery record should be created
      And no new message should be sent

      Examples:
        | problem                |
        | invalid authentication |
        | an unknown message ID  |

    @edge @en_ac_24
    Scenario Outline: A callback reporting "<reported status>" cannot undo delivery
      Given "UserA" has an SMS marked as delivered
      When the app receives a verified callback for it with "<reported status>"
      Then UserA's SMS status should still show "Delivered"
      And the same notification should still have one SMS delivery record
      And no new SMS should be sent

      Examples:
        | reported status |
        | delivered       |
        | sent            |

    @edge @en_ac_25
    Scenario: Retry only the failed channel of an existing notification
      Given "UserA" still qualifies for email and SMS for "Campus Game Night"
      And UserA's event update was sent by email but failed by SMS
      And the SMS delivery can be tried again
      And the simulated provider will accept the retry and return a new message ID
      When the app retries the SMS through the simulated provider
      Then the simulated provider should receive one retry for the SMS
      And the existing SMS delivery should have the new message ID
      And UserA's history should still have only the original entry for that update
      And that entry should still have one delivery record for SMS
      And the email status should still show "Sent"
      And no additional email should be sent

    @edge @en_ac_25
    Scenario Outline: Skip an SMS retry if UserA <change>
      Given "UserA" has an event update with a failed SMS delivery that can be tried again
      And before the retry UserA <change>
      When the app processes the retry
      Then the simulated provider should receive no new SMS for that update
      And UserA's history should still have only the original entry for that update

      Examples:
        | change                 |
        | withdraws their RSVP     |
        | turns SMS off          |

    @edge @en_ac_25
    Scenario: Check an uncertain result before trying another send
      Given "UserA" has an event update with an uncertain SMS result
      And the simulated provider can confirm the original SMS was sent
      When the app processes the possible retry
      Then the app should check the original result with the simulated provider
      And the existing delivery should show that the SMS was sent
      And the provider should receive no second send request
