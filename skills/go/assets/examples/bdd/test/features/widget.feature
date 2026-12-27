Feature: Widget administration
  As a user of the widget service
  I want to register and fetch widgets by name
  So that my widgets are stored without duplicates

  Scenario: Register a widget successfully
    Given I register a widget named "Alpha"
    Then the registration succeeded

  Scenario: Registration with an empty name is rejected
    Given I register a widget named ""
    Then the registration failed with "widget name is required"

  Scenario: Duplicate names are rejected
    Given a widget named "Alpha" exists
    When I register a widget named "Alpha"
    Then the registration failed with "already exists"

  Scenario: Fetch a widget by ID
    Given a widget named "Alpha" exists
    When I fetch widget 1
    Then the fetched widget is named "Alpha"
