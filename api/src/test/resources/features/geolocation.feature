Feature: External geolocation provider

  @e2e @lr8-mock
  Scenario: A researcher looks up an IP through the WireMock provider
    Given an authenticated researcher for geolocation lookup
    When the researcher looks up the location of IP "8.8.8.8"
    Then the geolocation API returns HTTP 200
    And the geolocation response identifies IP "8.8.8.8" and country "US"

  @e2e @lr8-real
  Scenario: A researcher looks up an IP through the real provider
    Given an authenticated researcher for geolocation lookup
    When the researcher looks up the location of IP "8.8.8.8"
    Then the geolocation API returns HTTP 200
    And the geolocation response identifies IP "8.8.8.8" and a two-letter country code

  @e2e @lr8-mock
  Scenario: Invalid IP input is rejected before calling the provider
    Given an authenticated researcher for geolocation lookup
    When the researcher looks up the location of IP "not-an-ip"
    Then the geolocation API returns HTTP 400
