@wip @discovery @event_discovery
Feature: Event Discovery
  As a student looking for something to do
  I want to search and filter the events I am allowed to see
  So that I can quickly find events that fit my schedule and interests

  Background:
    Given these Lumaful events exist:
      | title              | category | location  | visibility | days_from_now | description                     |
      | Robotics Hackathon | Tech     | Brooklyn  | public     | 3             | Build robots overnight          |
      | Jazz in the Park   | Music    | Manhattan | public     | 5             | Live jazz quartet               |
      | AI Reading Group   | Tech     | Manhattan | public     | 7             | Discuss machine learning papers |
      | Founders Dinner    | Business | Manhattan | private    | 4             | Invite-only dinner for founders |
      | Spring Career Fair | Business | Brooklyn  | public     | -10           | Meet recruiters                 |

  Rule: ED1 - Search events by keyword

    @ed1 @happy
    Scenario: A keyword finds a matching event title
      Given I am browsing Lumaful as a visitor
      When I open event discovery
      And I search discovery for "hackathon"
      Then discovery should list only these events:
        | Robotics Hackathon |

    @ed1 @sad
    Scenario: A keyword with no matches shows an empty state
      Given I am browsing Lumaful as a visitor
      When I open event discovery
      And I search discovery for "underwater basket weaving"
      Then discovery should list no events
      And Lumaful should tell me "No events match your search."
      And the discovery search box should still contain "underwater basket weaving"

    @ed1 @edge
    Scenario: Search ignores letter case and extra spaces and also matches descriptions
      Given I am browsing Lumaful as a visitor
      When I open event discovery
      And I search discovery for "   MACHINE learning  "
      Then discovery should list only these events:
        | AI Reading Group |

  Rule: ED2 - Filter events by category and location

    @ed2 @happy
    Scenario: Filtering by category shows only that category
      Given I am browsing Lumaful as a visitor
      When I open event discovery
      And I filter discovery by category "Tech"
      Then discovery should list only these events:
        | Robotics Hackathon |
        | AI Reading Group   |

    @ed2 @sad
    Scenario: A category and location with no overlap shows an empty state
      Given I am browsing Lumaful as a visitor
      When I open event discovery
      And I filter discovery by category "Music" and location "Brooklyn"
      Then discovery should list no events
      And Lumaful should tell me "No events match your search."

    @ed2 @edge
    Scenario: Clearing filters brings back every upcoming public event
      Given I am browsing Lumaful as a visitor
      When I open event discovery
      And I filter discovery by category "Tech" and location "Manhattan"
      And I clear the discovery filters
      Then discovery should list only these events:
        | Robotics Hackathon |
        | Jazz in the Park   |
        | AI Reading Group   |

    @ed2 @edge
    Scenario: Keyword, category and location must all match together
      Given these Lumaful events exist:
        | title                | category | location  | visibility | days_from_now | description            |
        | Trivia Showdown      | Tech     | Brooklyn  | public     | 2             | Tech trivia night      |
        | Trivia Concert       | Music    | Brooklyn  | public     | 2             | Music trivia and songs |
        | Trivia Uptown        | Tech     | Manhattan | public     | 2             | Tech trivia uptown     |
        | Brooklyn Tech Social | Tech     | Brooklyn  | public     | 2             | Meet other developers  |
      And I am browsing Lumaful as a visitor
      When I open event discovery
      And I search discovery for "trivia" with category "Tech" and location "Brooklyn"
      Then discovery should list only these events:
        | Trivia Showdown |

  Rule: ED3 - Discovery only shows events the viewer may attend

    @ed3 @happy
    Scenario: A visitor filtering by location sees only public events there
      Given I am browsing Lumaful as a visitor
      When I open event discovery
      And I filter discovery by location "Manhattan"
      Then discovery should list only these events:
        | Jazz in the Park |
        | AI Reading Group |

    @ed3 @sad
    Scenario: A visitor cannot open a private event by its URL
      Given I am browsing Lumaful as a visitor
      When I open the event page for "Founders Dinner"
      Then I should be sent to the Lumaful sign-in page
      And Lumaful should tell me "Sign in to view this event."
      And I should not see the details of "Founders Dinner"

    @ed3 @edge
    Scenario: Past events are hidden even when searched by exact title
      Given I am browsing Lumaful as a visitor
      When I open event discovery
      And I search discovery for "Spring Career Fair"
      Then discovery should list no events
      And Lumaful should tell me "No events match your search."
