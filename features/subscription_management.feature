@subscription @account_flow
Feature: Subscription management
  As a signed-in user
  I want to see my plan and move between Free and Premium
  So that I can unlock Premium hosting features and stop paying when I no longer need them

  Free hosts may run 2 active events at once. Premium hosts may run 5 and
  may mark their events as Featured. Stripe Checkout runs in test mode, and
  signed Stripe webhooks keep local subscription status in sync.

  # Story 1: View my current plan

  @wip @happy
  Scenario: A Free user sees the Free plan and an upgrade option
    Given I am signed in as "free@campus.test" on the Free plan
    When I open my subscription page
    Then I see "Current plan: Free"
    And I see "Host up to 2 active events"
    And I should be offered an "Upgrade to Premium" button

  @wip @happy
  Scenario: A Premium user sees the renewal date and a switch option
    Given I am signed in as "premium@campus.test" with Premium renewing in 20 days
    When I open my subscription page
    Then I see "Current plan: Premium"
    And I see "Host up to 5 active events"
    And I should see the renewal date 20 days from today
    And I should be offered a "Switch to Free" button
    And I should not be offered a "Upgrade to Premium" button

  @wip @sad
  Scenario: A visitor must sign in to see subscription details
    When I open my subscription page
    Then I should be on the sign-in page
    And I do not see "Current plan"

  @wip @edge
  Scenario: A Premium subscription that Stripe has ended is shown as Free
    Given I am signed in as "lapsed@campus.test" with a Premium subscription that ended 3 days ago
    When I open my subscription page
    Then I see "Current plan: Free"
    And I should be offered an "Upgrade to Premium" button
    And "lapsed@campus.test" should not have Premium access

  @wip @edge
  Scenario: A new account with no subscription record is on the Free plan
    Given I am on "the sign up page"
    When I submit these registration details:
      | Name                  | New Member     |
      | Email                 | new@campus.test    |
      | Password              | CampusPass123! |
      | Password confirmation | CampusPass123! |
    And I open my subscription page
    Then I see "Current plan: Free"
    And "new@campus.test" should have no subscription record

  # Story 2: Upgrade to Premium

  @wip @happy
  Scenario: Upgrade to Premium after Stripe confirms the payment
    Given I am signed in as "free@campus.test" on the Free plan
    When I open my subscription page
    And I click "Upgrade to Premium"
    Then I see "Premium: $5.00 per month"
    And I should be offered a "Continue to secure payment" button
    When Stripe confirms a Premium checkout for "free@campus.test"
    And I return from a successful checkout
    Then I see "Current plan: Premium"
    And "free@campus.test" should have Premium access
    And "free@campus.test" should have exactly 1 active subscription

  @wip @sad
  Scenario: A canceled checkout leaves the user on Free
    Given I am signed in as "free@campus.test" on the Free plan
    When I return from a canceled checkout
    Then I see "Your payment was not completed. You are still on the Free plan."
    And "free@campus.test" should not have Premium access
    And "free@campus.test" should have no subscription record

  @wip @sad
  Scenario: A webhook with an invalid signature is rejected
    Given an account exists for "free@campus.test"
    When someone sends a Premium checkout webhook for "free@campus.test" with an invalid signature
    Then the webhook should be rejected with status 400
    And "free@campus.test" should not have Premium access
    And "free@campus.test" should have no subscription record

  @sad
  Scenario: An account update cannot grant Premium
    Given I am signed in as "free@campus.test" on the Free plan
    When I submit an account update for "free@campus.test" that sets the plan to Premium
    Then "free@campus.test" should not have Premium access
    And "free@campus.test" should be on the Free plan

  @wip @edge
  Scenario: A duplicate checkout confirmation creates only one subscription
    Given an account exists for "free@campus.test"
    When Stripe confirms a Premium checkout for "free@campus.test"
    And Stripe sends the same Premium checkout confirmation for "free@campus.test" again
    Then "free@campus.test" should have exactly 1 active subscription
    And "free@campus.test" should have Premium access

  @wip @edge
  Scenario: Returning before Stripe confirms shows a pending message
    Given I am signed in as "free@campus.test" on the Free plan
    When I return from a successful checkout
    Then I see "We're confirming your payment."
    And "free@campus.test" should not have Premium access
    When Stripe confirms a Premium checkout for "free@campus.test"
    And I open my subscription page
    Then I see "Current plan: Premium"

  @wip @edge
  Scenario: An existing Premium user cannot start a second checkout
    Given I am signed in as "premium@campus.test" with Premium renewing in 20 days
    When I request a Premium checkout directly
    Then I see "You already have Premium."
    And "premium@campus.test" should have exactly 1 active subscription

  # Story 3: Switch back to Free

  @wip @happy
  Scenario: Switching to Free keeps Premium until the paid period ends
    Given I am signed in as "premium@campus.test" with Premium renewing in 20 days
    When I open my subscription page
    And I click "Switch to Free"
    And I click "Confirm switch to Free"
    Then I should see that Premium ends 20 days from today
    And "premium@campus.test" should have Premium access
    And the subscription for "premium@campus.test" should be set to cancel at period end

  @wip @happy
  Scenario: The user moves to Free when Stripe ends the subscription
    Given I am signed in as "premium@campus.test" with Premium renewing in 20 days
    When Stripe reports that the subscription for "premium@campus.test" has ended
    And I open my subscription page
    Then I see "Current plan: Free"
    And "premium@campus.test" should not have Premium access

  @wip @sad
  Scenario: Keeping Premium on the confirmation page changes nothing
    Given I am signed in as "premium@campus.test" with Premium renewing in 20 days
    When I open my subscription page
    And I click "Switch to Free"
    And I click "Keep Premium"
    Then I see "Current plan: Premium"
    And the subscription for "premium@campus.test" should not be set to cancel
    When I sign in again as "free@campus.test" on the Free plan
    And I request a switch to Free directly
    Then I see "You are already on the Free plan."

  @wip @edge
  Scenario: Ending Premium clears Featured labels but keeps every event
    Given I am signed in as "premium@campus.test" with Premium renewing in 20 days
    And "premium@campus.test" hosts these upcoming events:
      | title              | featured |
      | Startup Demo Night | true     |
      | Resume Workshop    | true     |
      | Coffee Chat        | false    |
      | Study Jam          | false    |
    When Stripe reports that the subscription for "premium@campus.test" has ended
    Then "premium@campus.test" should still host 4 events
    And none of the events hosted by "premium@campus.test" should be Featured
    When I open my subscription page
    Then I see "You are hosting 4 active events. The Free plan allows 2."
    And I see "You can't publish new events until you are below the limit."

  @wip @edge
  Scenario: Resume Premium before the paid period ends
    Given I am signed in as "premium@campus.test" with Premium ending in 5 days
    When I open my subscription page
    And I click "Resume Premium"
    Then I should see the renewal date 5 days from today
    And the subscription for "premium@campus.test" should not be set to cancel
    And "premium@campus.test" should have exactly 1 active subscription
