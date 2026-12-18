Feature: The company concerned is reminded on every screen of the form

  As a candidate or a mandataire
  I want to see at any time for which company I am filling in the form
  So that I never mix up two applications

  Scenario: A candidate filling in a solo application sees their company
    Given a public market exists
    And a candidate application exists for SIRET "73282932000074"
    And a candidate "candidat@example.com" has a valid magic link token
    And I visit the magic link
    When I visit the step "market_information" of my application
    Then I should see the company banner "Formulaire de candidature de votre entreprise :" with SIRET "732 829 320 00074"

  Scenario: The mandataire filling in the form of a co-traitant sees its company and SIRET
    Given the groupement feature flag is enabled
    And a public market exists
    And a candidate application exists for SIRET "73282932000074"
    And this application leads a grouping as mandataire "mandataire@example.com"
    And the grouping has invited the co-traitant "Menuiserie de Loire SARL" with SIRET "80245139601003" and email "contact@menuiseries-loire.fr"
    And I am authenticated as the mandataire of this grouping
    When I visit the grouping dashboard
    And I edit the form of the co-traitant "80245139601003"
    Then I should see the company banner "Formulaire de candidature du co-traitant :" with SIRET "802 451 396 01003"
    And I should see the form banner for "Menuiserie de Loire SARL"
