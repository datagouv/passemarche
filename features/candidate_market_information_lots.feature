Feature: Candidate tells the lots of the consultation from the lots they apply to

  As a candidate, alone, mandataire or co-traitant
  I want to see the lots I apply to next to every lot of the consultation
  So that I know from the start of the form which lots my application covers

  Background:
    Given the groupement feature flag is enabled
    And a public market exists
    And the public market has the lots "Gros œuvre", "Nettoyage" and "Mobilier"
    And a candidate application exists for SIRET "73282932000074"

  Scenario: A candidate applying alone sees every lot and the lots they chose (CA-1)
    Given the application applies alone to the lots "Gros œuvre" and "Mobilier"
    And I am authenticated for my application
    When the candidate visits the market information step
    Then the market information page should list every lot of the consultation
    And the market information page should highlight the lots "Gros œuvre" and "Mobilier" with their names

  Scenario: A co-traitant sees the lot of their application (CA-2)
    Given this application leads a grouping as mandataire "mandataire@example.com"
    And I am authenticated as a co-traitant of this grouping
    And the co-traitant applies to the lot "Nettoyage"
    When I visit my co-traitant form step "market_information"
    Then the market information page should list every lot of the consultation
    And the market information page should highlight the lot "Nettoyage" with its name
