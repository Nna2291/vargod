Feature: JWT authentication

  @e2e
  Scenario: A registered researcher can log in and call a protected endpoint
    Given a unique researcher identity
    When the researcher registers and logs in with the same password
    Then the API returns a bearer token
    And the token identifies the researcher at the profile endpoint

  @e2e
  Scenario: Invalid credentials are rejected and logged
    Given a registered researcher
    When the researcher submits an incorrect password
    Then the API returns HTTP 401
    And the response does not contain an access token

  @pending-product-capabilities
  Scenario: Second factor, attempt limit, recovery and planned password change
    Given a test user with a temporary email inbox
    When the user verifies an email one-time code and changes an expired password
    Then repeated failures are rate limited and the user can recover the account
