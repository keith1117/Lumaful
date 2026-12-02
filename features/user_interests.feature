@wip @discovery @user_interests
Feature: User Interests
  As a student on Lumaful
  I want to keep a list of my interests on my profile
  So that Lumaful can recommend events and match me with people like me

  Interests come from a preset list (Tech, Music, Sports, Art, Business) and
  a student may also add their own. A student has at most 10 interests.

  Rule: UI1 - Choose my interests

    @ui1 @happy
    Scenario: A student picks interests from the preset list
      Given I am signed in to Lumaful as "Jacob Elordi"
      When I open my interests page
      And I tick the interests "Tech, Music"
      And I save my interests
      Then Lumaful should tell me "Your interests were saved."
      And my profile should list exactly the interests "Tech, Music"

    @ui1 @sad
    Scenario: A custom interest that is too long is rejected
      Given I am signed in to Lumaful as "Jacob Elordi"
      When I open my interests page
      And I add the custom interest "Competitive underwater basket weaving club"
      And I save my interests
      Then Lumaful should tell me "Each interest must be 30 characters or fewer."
      And "Jacob Elordi" should have no interests

    @ui1 @edge
    Scenario: A custom interest that repeats a preset one is saved only once
      Given I am signed in to Lumaful as "Jacob Elordi"
      When I open my interests page
      And I tick the interests "Tech"
      And I add the custom interest "  tech  "
      And I save my interests
      Then my profile should list exactly the interests "Tech"

  Rule: UI2 - Change or remove my interests

    @ui2 @happy
    Scenario: A student removes one interest and keeps the rest
      Given I am signed in to Lumaful as "Jacob Elordi"
      And I am interested in "Tech, Music"
      When I open my interests page
      And I untick the interests "Music"
      And I save my interests
      Then my profile should list exactly the interests "Tech"

    @ui2 @sad
    Scenario: A student cannot change another student's interests
      Given "Priya Shah" is interested in "Art"
      And I am signed in to Lumaful as "Jacob Elordi"
      When I try to replace the interests of "Priya Shah" with "Sports"
      Then Lumaful should tell me "You can only edit your own interests."
      And "Priya Shah" should still be interested in exactly "Art"

    @ui2 @edge
    Scenario: Removing every interest shows a prompt to pick some
      Given I am signed in to Lumaful as "Jacob Elordi"
      And I am interested in "Tech"
      When I open my interests page
      And I untick the interests "Tech"
      And I save my interests
      Then Lumaful should tell me "You haven't picked any interests yet."
      And "Jacob Elordi" should have no interests

  Rule: UI3 - Get event recommendations from my interests

    Background:
      Given these Lumaful events exist:
        | title              | category | visibility | days_from_now |
        | Robotics Hackathon | Tech     | public     | 3             |
        | Jazz in the Park   | Music    | public     | 5             |

    @ui3 @happy
    Scenario: Discovery recommends events that match my interests
      Given I am signed in to Lumaful as "Jacob Elordi"
      And I am interested in "Tech"
      When I open event discovery
      Then my recommended events should be exactly:
        | Robotics Hackathon |

    @ui3 @sad
    Scenario: A visitor is asked to sign in for recommendations
      Given I am browsing Lumaful as a visitor
      When I open event discovery
      Then I should not see a recommended events section
      And Lumaful should tell me "Sign in and pick your interests to get recommendations."

    @ui3 @edge
    Scenario: No upcoming event matches my interests
      Given I am signed in to Lumaful as "Jacob Elordi"
      And I am interested in "Sports"
      When I open event discovery
      Then my recommended events should be empty
      And Lumaful should tell me "No recommended events right now. Try adding more interests."
