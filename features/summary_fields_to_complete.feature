# frozen_string_literal: true

@summary_fields_to_complete
Feature: Fields to complete on the summary page (FAS-678)
  En tant que candidat
  Je souhaite repérer sur la synthèse ce qu'il me reste à renseigner
  Afin de compléter ma candidature avant la date limite

  Background:
    Given an editor exists
    And a public market with only mandatory market attributes exists

  Scenario: An empty field is flagged for a solo application
    Given a market application exists for this market
    When I visit the candidate summary page
    Then I should see "À renseigner"
    And I should not see "Non renseigné"
    And I should see the fields to complete banner

  Scenario: No reminder once every field is filled
    Given a market application exists for this market
    And every field of the market application is filled
    When I visit the candidate summary page
    Then I should not see "À renseigner"
    And I should not see the fields to complete banner

  Scenario: An empty field is flagged for a co-traitant of a grouping
    Given a market application exists for this market
    And this application leads a grouping as mandataire "mandataire@example.com"
    And I am authenticated as a co-traitant of this grouping
    When I visit my co-traitant form step "summary"
    Then I should see "À renseigner"
    And I should see the fields to complete banner

  Scenario: The workforce saved with every box empty is flagged
    Given a market application exists for this market
    And every field of the market application is filled
    And the market also asks for the workforce, left empty by the candidate
    When I visit the candidate summary page
    Then I should see "À renseigner"
    And I should see the fields to complete banner

  Scenario: The people involved presented with a file only are not flagged
    Given a market application exists for this market
    And every field of the market application is filled
    And the market also asks for the people involved, presented with the file "equipe.pdf" only
    When I visit the candidate summary page
    Then I should see "equipe.pdf"
    And I should not see "À renseigner"
    And I should not see the fields to complete banner

  Scenario: The turnover is flagged when the API found no fiscal year
    Given a market application exists for this market
    And every field of the market application is filled
    And the market also asks for the turnover, for which the API found no fiscal year
    When I visit the candidate summary page
    Then I should see "À renseigner"
    And I should see the fields to complete banner
