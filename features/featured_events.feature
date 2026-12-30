@dashboard_bdd @allow-rescue
Feature: Featured Events

  Rule: Feature my own events

    @wip @fe1 @happy
    Scenario: A Premium host features their own event
      Given I sign in as a Premium member
      And I host "Campus Mixer"
      When I edit "Campus Mixer"
      And I save it as Featured
      When I visit the event details for "Campus Mixer"
      Then I see the Featured badge

    @wip @fe1 @sad
    Scenario: A Free host cannot feature an event
      Given I sign in as a Free member
      And I host "Campus Mixer"
      When I edit "Campus Mixer"
      Then I see "Featuring events requires Premium."
      And I cannot select Featured

    @wip @fe1 @edge
    Scenario: A Premium host opens another host’s edit URL
      Given I sign in as a Premium member
      And another member hosts "Campus Mixer"
      When I edit "Campus Mixer"
      Then I am redirected from the edit page for "Campus Mixer"
      And I see "You are not authorized to manage this event."
      And I cannot submit an event update
      And I cannot select Featured

  Rule: Browse a feed ordered by date

    @wip @fe2 @happy
    Scenario: A later Featured event comes first on the same day
      Given discovery has these events:
        | title | day | hour | visibility | featured |
        | Morning Meetup | 10 | 9 | public | no |
        | Evening Mixer | 10 | 18 | public | yes |
      When I go to "the events page"
      Then discovery lists these events in order:
        | Evening Mixer |
        | Morning Meetup |

    @fe2 @sad
    Scenario: Public discovery excludes a private Featured event
      Given discovery has these events:
        | title | day | hour | visibility | featured |
        | Private Mixer | 10 | 18 | private | yes |
        | Public Meetup | 10 | 9 | public | no |
      When I go to "the events page"
      Then discovery lists these events in order:
        | Public Meetup |

    @wip @fe2 @edge
    Scenario: Date comes first and start time orders each group
      Given discovery has these events:
        | title | day | hour | visibility | featured |
        | Late Regular | 10 | 17 | public | no |
        | Later Date Pick | 11 | 9 | public | yes |
        | Late Featured | 10 | 19 | public | yes |
        | Early Regular | 10 | 9 | public | no |
        | Early Featured | 10 | 12 | public | yes |
      When I go to "the events page"
      Then discovery lists these events in order:
        | Early Featured |
        | Late Featured |
        | Early Regular |
        | Late Regular |
        | Later Date Pick |

  Rule: Find Featured events on a selected date

    @wip @fe3 @happy
    Scenario: A date filter keeps only events on that date
      Given discovery has these events:
        | title | day | hour | visibility | featured |
        | Morning Meetup | 10 | 9 | public | no |
        | Tomorrow Mixer | 11 | 18 | public | yes |
        | Evening Mixer | 10 | 18 | public | yes |
      When I visit discovery for the date 10 days from now
      Then discovery lists these events in order:
        | Evening Mixer |
        | Morning Meetup |

    @wip @fe3 @sad
    Scenario: No events match the selected date
      Given discovery has these events:
        | title | day | hour | visibility | featured |
        | Tomorrow Mixer | 11 | 18 | public | yes |
      When I visit discovery for the date 10 days from now
      Then discovery shows no events and says "No events match your filters."

    @wip @fe3 @edge
    Scenario: Only the regular event is visible on a selected date
      Given discovery has these events:
        | title | day | hour | visibility | featured |
        | Private Mixer | 10 | 18 | private | yes |
        | Public Meetup | 10 | 9 | public | no |
        | Tomorrow Mixer | 11 | 18 | public | yes |
      When I visit discovery for the date 10 days from now
      Then discovery lists these events in order:
        | Public Meetup |
      And I do not see "No events match your filters."
