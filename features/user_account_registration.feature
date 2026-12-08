@registration @account_flow
Feature: User account registration
  As a new unauthenticated visitor
  I want to create a Lumaful account
  So that I can RSVP for events and participate in the platform

  Background:
    Given I am on "the sign up page"

  @wip @happy
  Scenario: Register with valid information and receive standard account access
    When I submit these registration details:
      | Name                  | Casey Doe        |
      | Email                 | casey@campus.test    |
      | Password              | CampusPass123!   |
      | Password confirmation | CampusPass123!   |
    Then I see "Welcome! You have signed up successfully."
    And exactly 1 account should exist for "casey@campus.test"
    And the account "casey@campus.test" should have the User role and Free plan
    And the stored password for "casey@campus.test" should be encrypted

  @wip @sad
  Scenario Outline: Reject missing required registration information
    When I fill in valid registration details
    And I clear the registration field "<field>"
    And I click "Sign up"
    Then I see "<error>"
    And no new account should have been created

    Examples:
      | field                 | error                                 |
      | Name                  | Name can't be blank                   |
      | Email                 | Email can't be blank                  |
      | Password              | Password can't be blank               |
      | Password confirmation | Password confirmation can't be blank  |

  @wip @edge
  Scenario Outline: Reject an email already registered with different formatting
    Given an account exists for "casey@campus.test"
    When I submit these registration details:
      | Name                  | Another Casey    |
      | Email                 | <email>          |
      | Password              | CampusPass123!   |
      | Password confirmation | CampusPass123!   |
    Then I see "Email has already been taken"
    And no new account should have been created
    And exactly 1 account should exist for "casey@campus.test"

    Examples:
      | email              |
      | casey@campus.test      |
      | CASEY@CAMPUS.TEST      |

  @wip @edge
  Scenario: Ignore surrounding spaces when checking email uniqueness
    Given an account exists for "casey@campus.test"
    When I fill in valid registration details
    And I enter "  Casey@campus.test  " in the registration field "Email"
    And I click "Sign up"
    Then I see "Email has already been taken"
    And no new account should have been created
    And exactly 1 account should exist for "casey@campus.test"

  @wip @sad
  Scenario Outline: Explain invalid email and password information
    When I submit these registration details:
      | Name                  | Casey Doe      |
      | Email                 | <email>        |
      | Password              | <password>     |
      | Password confirmation | <confirmation> |
    Then I see "<error>"
    And no new account should have been created
    And the registration form should retain "Casey Doe" and "<email>"

    Examples:
      | email         | password       | confirmation   | error                                         |
      | casey@        | CampusPass123! | CampusPass123! | Email is invalid                              |
      | casey@campus.test | Short12        | Short12        | Password is too short                         |
      | casey@campus.test | CampusPass123! | Different123!  | Password confirmation doesn't match Password  |

  @wip @happy
  Scenario: Correct invalid information and resubmit
    When I submit these registration details:
      | Name                  | Casey Doe      |
      | Email                 | casey@         |
      | Password              | CampusPass123! |
      | Password confirmation | CampusPass123! |
    Then I see "Email is invalid"
    And the registration form should retain "Casey Doe" and "casey@"
    When I submit these registration details:
      | Name                  | Casey Doe      |
      | Email                 | casey@campus.test  |
      | Password              | CampusPass123! |
      | Password confirmation | CampusPass123! |
    Then exactly 1 account should exist for "casey@campus.test"
    And I see "Welcome! You have signed up successfully."

  @wip @edge
  Scenario: Accept a password at the eight-character minimum
    When I submit these registration details:
      | Name                  | Casey Doe     |
      | Email                 | casey@campus.test |
      | Password              | Campus12      |
      | Password confirmation | Campus12      |
    Then exactly 1 account should exist for "casey@campus.test"
    And I see "Welcome! You have signed up successfully."

  @wip @happy
  Scenario: Sign in after registration and RSVP to a public event
    Given a public event "Campus Social" exists
    When I register and sign out as "casey@campus.test"
    And I sign in as "casey@campus.test" with password "CampusPass123!"
    And I open the event "Campus Social"
    And I click "Going"
    Then I see "You're going!"
    And "casey@campus.test" should have a Going RSVP for "Campus Social"

  @wip @sad
  Scenario: An incorrect password does not authenticate a registered user
    When I register and sign out as "casey@campus.test"
    And I sign in as "casey@campus.test" with password "WrongPassword123!"
    Then I see "Invalid Email or password."
    When I visit the protected dashboard
    Then I should be on the sign-in page

  @wip @edge
  Scenario: Registration does not verify a school email automatically
    Given a school-restricted event "Example University Students Only" exists
    When I submit these registration details:
      | Name                  | Casey Doe      |
      | Email                 | casey@campus.test  |
      | Password              | CampusPass123! |
      | Password confirmation | CampusPass123! |
    Then the account "casey@campus.test" should not have verified school affiliation
    When I open the event "Example University Students Only"
    Then I see "Verify your school email"
    And I should not be offered a "Going" button

  @sad
  Scenario: A visitor can browse public events but cannot RSVP without signing in
    Given a public event "Campus Social" exists
    When I open the event "Campus Social"
    Then I see "Campus Social"
    When I click "Going"
    Then I should be on the sign-in page
    And I see "You need to sign in to RSVP."
    And the event "Campus Social" should have no RSVPs
