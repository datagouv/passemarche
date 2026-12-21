Feature: One person at a time on the form of a co-traitant

  As the mandataire or a co-traitant of a grouping
  I want to be told when someone else is already editing a form
  So that our entries never overwrite each other

  Background:
    Given the groupement feature flag is enabled
    And a public market exists
    And a candidate application exists for SIRET "73282932000074"
    And this application leads a grouping as mandataire "mandataire@example.com"
    And the grouping has invited the co-traitant "Menuiserie de Loire SARL" with SIRET "80245139601003" and email "contact@menuiseries-loire.fr"

  Scenario: The mandataire is told that the co-traitant is editing their form
    Given the co-traitant "80245139601003" is editing their form
    And I am authenticated as the mandataire of this grouping
    When I visit the grouping dashboard
    And I edit the form of the co-traitant "80245139601003"
    Then I should be on the grouping dashboard
    And I should see "Une modification est déjà en cours"

  Scenario: The mandataire reads the form while the co-traitant is editing it
    Given the co-traitant "80245139601003" is editing their form
    And I am authenticated as the mandataire of this grouping
    When I visit the grouping dashboard
    And I edit the form of the co-traitant "80245139601003"
    And I click on "Consulter en lecture seule"
    Then I should see the form banner for "Menuiserie de Loire SARL"
    And the form of the co-traitant "80245139601003" should still be locked by the co-traitant

  Scenario: The mandataire tries again once the co-traitant is done
    Given the co-traitant "80245139601003" is editing their form
    And I am authenticated as the mandataire of this grouping
    When I visit the grouping dashboard
    And I edit the form of the co-traitant "80245139601003"
    And the co-traitant "80245139601003" has finished their edition
    And I click on "Réessayer"
    Then I should see the form banner for "Menuiserie de Loire SARL"
    And I should not see "Une modification est déjà en cours"

  Scenario: The mandataire takes over once the co-traitant stayed inactive for 30 minutes
    Given the co-traitant "80245139601003" is editing their form
    And I am authenticated as the mandataire of this grouping
    When the co-traitant stays inactive for the whole edit session
    And I visit the grouping dashboard
    And I edit the form of the co-traitant "80245139601003"
    Then I should see the form banner for "Menuiserie de Loire SARL"

  Scenario: The co-traitant is told that the mandataire is editing their form
    Given the mandataire is editing the form of the co-traitant "80245139601003"
    And I am authenticated as the co-traitant "80245139601003"
    When I visit the form step "market_information" of the co-traitant "80245139601003"
    Then I should be on the grouping dashboard of the co-traitant "80245139601003"
    And I should see "Une modification est déjà en cours"

  @javascript
  Scenario: The co-traitant keeps the form while typing past the end of the edit session
    Given the public market asks for a contact text field
    And I am authenticated as the co-traitant "80245139601003"
    And I visit the form step "contact" of the co-traitant "80245139601003"
    And the edit session on the form of the co-traitant "80245139601003" is about to end
    When I type in the form
    Then the edit session on the form of the co-traitant "80245139601003" should last another 30 minutes

  @javascript
  Scenario: The co-traitant is sent away while typing once the mandataire took the form over
    Given the public market asks for a contact text field
    And I am authenticated as the co-traitant "80245139601003"
    And I visit the form step "contact" of the co-traitant "80245139601003"
    And the mandataire takes the form of the co-traitant "80245139601003" over
    When I type in the form
    Then I should be on the grouping dashboard of the co-traitant "80245139601003"
    And I should see "Une modification est déjà en cours"
