@dashboard_bdd @allow-rescue
Feature: User Dashboard

  Rule: Review the events I host

    @ud1 @happy
    Scenario: A host opens an event edit page from Hosting
      Given I sign in to view my dashboard
      And I host "Campus Mixer"
      When I open my dashboard
      Then Hosting lists "Campus Mixer"
      When I choose "Edit Event" for "Campus Mixer" under "Hosting"
      Then I am editing "Campus Mixer"

    @ud1 @edge
    Scenario: Hosting keeps ended and canceled events without edit links
      Given I am signed in as "dashboard@example.test"
      And I have created an event "Alumni Panel" that ended 2 days ago
      And I have created a public event "Club Night"
      And the event "Club Night" has been canceled
      When I open my dashboard
      Then Hosting lists "Alumni Panel" without an Edit Event link
      And Hosting lists "Club Night" without an Edit Event link

    @ud1 @sad
    Scenario: A guest visits the dashboard
      When I open my dashboard
      Then the dashboard sends me to sign in

    @ud1 @edge
    Scenario: A member attends but hosts nothing
      Given I sign in to view my dashboard
      And another member hosts "Running Club"
      And I respond "Going" to "Running Club"
      When I open my dashboard
      Then "Hosting" says "You are not hosting any events."
      And Attending shows "Running Club" as "Going"

  Rule: Review my upcoming attendance

    @ud2 @happy
    Scenario: Going events appear in schedule order
      Given I sign in to view my dashboard
      And another member hosts "Film Night" 12 days from now
      And another member hosts "Running Club" 10 days from now
      And another member's event "Alumni Panel" ended 2 days ago
      And I respond "Going" to "Film Night"
      And I respond "Going" to "Running Club"
      And I respond "Going" to "Alumni Panel"
      When I open my dashboard
      Then Attending lists these events in order:
        | Running Club |
        | Film Night |
      And Attending shows "Running Club" as "Going"
      And Attending shows "Film Night" as "Going"
      And Attending does not list "Alumni Panel"

    @ud2 @sad
    Scenario: Other members’ responses and declined events are excluded
      Given I sign in to view my dashboard
      And another member hosts "Study Group"
      And another member hosts "Film Night"
      And a different attendee responds "Going" to "Study Group"
      And I respond "Can't Go" to "Film Night"
      When I open my dashboard
      Then "Attending" says "You have no upcoming RSVPs."
      And Attending does not list "Study Group"
      And Attending does not list "Film Night"

    @ud2 @edge
    Scenario: A Maybe event appears without any Going events
      Given I sign in to view my dashboard
      And another member hosts "Design Meetup"
      And I respond "Maybe" to "Design Meetup"
      When I open my dashboard
      Then Attending shows "Design Meetup" as "Maybe"

  Rule: Manage my RSVP from the dashboard

    @ud3 @happy
    Scenario: Changing a response updates the dashboard
      Given I sign in to view my dashboard
      And another member hosts "Design Meetup"
      And I respond "Going" to "Design Meetup"
      When I open my dashboard
      And I choose "Change RSVP" for "Design Meetup" under "Attending"
      And I change my response for "Design Meetup" to "Maybe"
      And I open my dashboard
      Then Attending shows "Design Meetup" as "Maybe"

    @ud3 @sad
    Scenario: Changing a response cannot overwrite another attendee's RSVP
      Given I sign in to view my dashboard
      And another member hosts "Design Meetup"
      And a different attendee responds "Going" to "Design Meetup"
      And I respond "Going" to "Design Meetup"
      When I open my dashboard
      And I choose "Change RSVP" for "Design Meetup" under "Attending"
      And I change my response for "Design Meetup" to "Maybe"
      And I open my dashboard
      Then Attending shows "Design Meetup" as "Maybe"
      And the other attendee's response is unchanged

    @ud3 @edge
    Scenario: Declining the last RSVP leaves Attending empty
      Given I sign in to view my dashboard
      And another member hosts "Design Meetup"
      And I respond "Going" to "Design Meetup"
      When I open my dashboard
      And I choose "Change RSVP" for "Design Meetup" under "Attending"
      And I change my response for "Design Meetup" to "Can't Go"
      And I open my dashboard
      Then "Attending" says "You have no upcoming RSVPs."
      And Attending does not list "Design Meetup"
