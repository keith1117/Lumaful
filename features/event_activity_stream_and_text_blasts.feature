@dashboard_bdd @allow-rescue @activity_stream
Feature: Event Activity Stream and Text Blasts

  Rule: Read updates for an event

    @as1 @happy
    Scenario: Recent activity comes first
      Given I sign in to view event activity
      And another member hosts "Club Showcase"
      And I respond "Going" to "Club Showcase"
      And "Club Showcase" has these recorded entries:
        | kind        | actor        | text                   | minutes ago |
        | rsvp_update | Alex         | Alex RSVP'd Going      | 30          |
        | host_update | Morgan Host  | Room changed to 205    | 20          |
        | comment     | Avery Member | Is there a dress code? | 10          |
      When I visit the event details for "Club Showcase"
      Then the stream lists these entries in order:
        | kind        | text                   |
        | comment     | Is there a dress code? |
        | host_update | Room changed to 205    |
        | rsvp_update | Alex RSVP'd Going      |

    @as1 @sad
    Scenario: A guest cannot read private activity
      Given a private event "Club Showcase" has a post "Members only update"
      When I visit the event details for "Club Showcase"
      Then the activity stream sends me to sign in
      And I do not see "Members only update"

    @as1 @edge
    Scenario: Activity from another event does not fill an empty stream
      Given another member hosts "Club Showcase"
      And another member hosts "Board Game Night"
      And "Board Game Night" has these recorded entries:
        | kind    | actor | text             | minutes ago |
        | comment | Alex  | Games start soon | 10          |
      When I visit the event details for "Club Showcase"
      Then the stream says "No activity yet."
      And I do not see "Games start soon"

  Rule: Post a comment

    @as2 @happy
    Scenario: An attendee posts a question
      Given I sign in to view event activity
      And another member hosts "Club Showcase"
      And I respond "Going" to "Club Showcase"
      When I visit the event details for "Club Showcase"
      And I post the comment "Can I bring a guest?"
      And I visit the event details for "Club Showcase"
      Then the stream shows my comment "Can I bring a guest?"

    @as2 @sad
    Scenario: A guest must sign in to post
      Given another member hosts "Club Showcase"
      When I visit the event details for "Club Showcase"
      Then the stream says "Sign in to comment."
      And I cannot post a comment

    @as2 @edge
    Scenario: A whitespace-only comment is rejected
      Given I sign in to view event activity
      And another member hosts "Club Showcase"
      And I respond "Going" to "Club Showcase"
      When I visit the event details for "Club Showcase"
      And I post a comment containing only spaces
      Then I see "Comment can't be blank"
      And "Club Showcase" has no saved comments

  Rule: Send an urgent text

    @as3 @happy
    Scenario: Only eligible attendees get a queued text
      Given I sign in to view event activity
      And I host "Club Showcase"
      And "Club Showcase" has these attendees and SMS preferences:
        | attendee | response | admission  | SMS opt-in | phone   |
        | Alex     | Going    | confirmed  | yes        | valid   |
        | Casey    | Going    | confirmed  | yes        | valid   |
        | Jamie    | Going    | confirmed  | no         | valid   |
        | Robin    | Can't Go | confirmed  | yes        | valid   |
        | Sam      | Going    | confirmed  | yes        | missing |
        | Taylor   | Going    | pending    | yes        | valid   |
        | Jordan   | Going    | waitlisted | yes        | valid   |
        | Drew     | Going    | confirmed  | yes        | invalid |
      When I visit the event details for "Club Showcase"
      And I send the text "Meet at the main entrance."
      Then I see "Text blast queued."
      And exactly these attendees have a queued text "Meet at the main entrance." for "Club Showcase":
        | Alex |
        | Casey |

    @as3 @sad
    Scenario: An attendee cannot send a host text blast
      Given I sign in to view event activity
      And another member hosts "Club Showcase"
      And I respond "Going" to "Club Showcase"
      When I visit the event details for "Club Showcase"
      Then I cannot send a text blast
      And no text blast deliveries are queued

    @as3 @edge
    Scenario: A host has RSVPs but none are eligible
      Given I sign in to view event activity
      And I host "Club Showcase"
      And "Club Showcase" has these attendees and SMS preferences:
        | attendee | response | admission  | SMS opt-in | phone   |
        | Jamie    | Going    | confirmed  | no         | valid   |
        | Sam      | Going    | confirmed  | yes        | missing |
        | Jordan   | Going    | waitlisted | yes        | valid   |
      When I visit the event details for "Club Showcase"
      And I send the text "Meet at the main entrance."
      Then I see "No attendees can receive this text."
      And no text blast deliveries are queued
