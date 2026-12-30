@discovery @attendee_matching
Feature: Attendee Matching / Buddy Check
  As a student going to an event
  I want to find other attendees who share my interests
  So that I can meet someone before or at the event instead of going alone

  Only attendees who RSVPed Going and chose to join buddy matching for an
  event can see, or be seen by, other attendees in that event's matches.

  Background:
    Given these Lumaful events exist:
      | title              | category | visibility | days_from_now |
      | Robotics Hackathon | Tech     | public     | 3             |

  Rule: AM1 - Join buddy matching for an event I am going to

    @am1 @happy
    Scenario: A Going attendee joins buddy matching
      Given I am signed in to Lumaful as "Jacob Elordi"
      And I have RSVPed "Going" to the Lumaful event "Robotics Hackathon"
      When I open the event page for "Robotics Hackathon"
      And I press the buddy button "Find a buddy"
      Then Lumaful should tell me "You're open to meeting other attendees."
      And I should see the buddy button "Leave buddy matching"

    @am1 @sad
    Scenario: An attendee who is not Going cannot join buddy matching
      Given I am signed in to Lumaful as "Jacob Elordi"
      And I have RSVPed "Maybe" to the Lumaful event "Robotics Hackathon"
      When I open the event page for "Robotics Hackathon"
      Then I should not see the buddy button "Find a buddy"
      And Lumaful should tell me "RSVP as Going to find a buddy."

    @am1 @edge
    Scenario: An attendee leaves buddy matching and disappears from matches
      Given I am signed in to Lumaful as "Jacob Elordi"
      And I am interested in "Tech"
      And I have RSVPed "Going" to the Lumaful event "Robotics Hackathon"
      And I have joined buddy matching for "Robotics Hackathon"
      And "Priya Shah" is interested in "Tech"
      And "Priya Shah" is going to "Robotics Hackathon" and open to buddies
      When I open the event page for "Robotics Hackathon"
      And I press the buddy button "Leave buddy matching"
      Then Lumaful should tell me "You left buddy matching."
      And "Priya Shah" should not see "Jacob Elordi" in the buddy matches for "Robotics Hackathon"

  Rule: AM2 - See attendees who share my interests

    Background:
      Given these attendees are going to "Robotics Hackathon":
        | name        | interests   | open to buddies |
        | Riley Chen  | Tech, Music | yes             |
        | Priya Shah  | Tech        | yes             |
        | Sam Lee     | Sports      | yes             |
        | Jordan Park | Tech, Music | no              |

    @am2 @happy
    Scenario: Matches are ordered by how many interests we share
      Given I am signed in to Lumaful as "Jacob Elordi"
      And I am interested in "Tech, Music"
      And I have RSVPed "Going" to the Lumaful event "Robotics Hackathon"
      And I have joined buddy matching for "Robotics Hackathon"
      When I open the buddy matches for "Robotics Hackathon"
      Then the buddy matches should be, in order:
        | Riley Chen | 2 shared interests: Music, Tech |
        | Priya Shah | 1 shared interest: Tech         |

    @am2 @sad
    Scenario: An attendee who has not joined buddy matching sees no one
      Given I am signed in to Lumaful as "Jacob Elordi"
      And I am interested in "Tech, Music"
      And I have RSVPed "Going" to the Lumaful event "Robotics Hackathon"
      When I open the buddy matches for "Robotics Hackathon"
      Then Lumaful should tell me "Join buddy matching to see who else is looking for a buddy."
      And I should not see any of these attendees: "Riley Chen, Priya Shah, Sam Lee, Jordan Park"

    @am2 @edge
    Scenario: No one shares my interests
      Given I am signed in to Lumaful as "Jacob Elordi"
      And I am interested in "Art"
      And I have RSVPed "Going" to the Lumaful event "Robotics Hackathon"
      And I have joined buddy matching for "Robotics Hackathon"
      When I open the buddy matches for "Robotics Hackathon"
      Then Lumaful should tell me "No buddies match your interests yet. Check back closer to the event."
      And I should not see any of these attendees: "Riley Chen, Priya Shah, Sam Lee, Jordan Park"

  Rule: AM3 - Send a buddy request

    Background:
      Given "Priya Shah" is interested in "Tech"
      And "Priya Shah" is going to "Robotics Hackathon" and open to buddies
      And I am signed in to Lumaful as "Jacob Elordi"
      And I am interested in "Tech"
      And I have RSVPed "Going" to the Lumaful event "Robotics Hackathon"
      And I have joined buddy matching for "Robotics Hackathon"

    @am3 @happy
    Scenario: A student sends a buddy request to a match
      When I open the buddy matches for "Robotics Hackathon"
      And I send a buddy request to "Priya Shah"
      Then Lumaful should tell me "Buddy request sent to Priya Shah."
      And the buddy match "Priya Shah" should show "Request pending"

    @am3 @sad
    Scenario: A student cannot send a second request to the same person
      Given I have already sent "Priya Shah" a buddy request for "Robotics Hackathon"
      When I open the buddy matches for "Robotics Hackathon"
      Then the buddy match "Priya Shah" should show "Request pending"
      And I should not be able to send a buddy request to "Priya Shah"

    @am3 @happy
    Scenario: The receiver accepts a buddy request
      Given I have already sent "Priya Shah" a buddy request for "Robotics Hackathon"
      When I am signed in to Lumaful as "Priya Shah"
      And I open the buddy matches for "Robotics Hackathon"
      And I accept the buddy request from "Jacob Elordi"
      Then Lumaful should tell me "You and Jacob Elordi are now buddies."
      And my buddies should include "Jacob Elordi"

    @am3 @sad
    Scenario: The receiver declines a buddy request
      Given I have already sent "Priya Shah" a buddy request for "Robotics Hackathon"
      When I am signed in to Lumaful as "Priya Shah"
      And I open the buddy matches for "Robotics Hackathon"
      And I decline the buddy request from "Jacob Elordi"
      Then Lumaful should tell me "Buddy request from Jacob Elordi declined."
      And my buddies should not include "Jacob Elordi"

    @am3 @edge
    Scenario: An accepted request shows the buddy under my buddies
      Given "Priya Shah" has accepted my buddy request for "Robotics Hackathon"
      When I open the buddy matches for "Robotics Hackathon"
      Then my buddies should include "Priya Shah"
      And I should not be able to send a buddy request to "Priya Shah"
