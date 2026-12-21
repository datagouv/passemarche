Feature: Mandataire fills in the form of a co-traitant

  As the mandataire of a grouping
  I want to complete or correct the form of one of my co-traitants
  So that I can prepare the grouping candidacy without waiting for them

  Background:
    Given the groupement feature flag is enabled
    And a public market exists
    And a candidate application exists for SIRET "73282932000074"
    And this application leads a grouping as mandataire "mandataire@example.com"
    And the grouping has invited the co-traitant "Menuiserie de Loire SARL" with SIRET "80245139601003" and email "contact@menuiseries-loire.fr"
    And I am authenticated as the mandataire of this grouping

  Scenario: The mandataire starts the form of a co-traitant who never connected
    When I visit the grouping dashboard
    Then the co-traitant "80245139601003" should have status "Invité"
    When I edit the form of the co-traitant "80245139601003"
    Then I should see the form banner for "Menuiserie de Loire SARL"
    When I visit the form step "market_information" of the co-traitant "80245139601003"
    Then I should see the form banner for "Menuiserie de Loire SARL"
    When I go on to the next step of the form
    Then I should see the form banner for "Menuiserie de Loire SARL"
    When I visit the grouping dashboard
    Then the co-traitant "80245139601003" should have status "En cours"
    And I should not see "Formulaire de candidature du co-traitant"

  Scenario: The journey of the mandataire starts with the lots of the co-traitant
    Given the market has a works lot and a services lot
    When I visit the grouping dashboard
    And I edit the form of the co-traitant "80245139601003"
    Then I should be on the lot selection of the co-traitant "80245139601003"
    And I should see the form banner for "Menuiserie de Loire SARL"

  Scenario: The co-traitant is told when the mandataire corrects a form they had transmitted
    Given the co-traitant "80245139601003" has transmitted their form
    And the market asks for a text field "draft_note" in the "economic_capacities" step
    When I visit the grouping dashboard
    And I edit the form of the co-traitant "80245139601003"
    And I visit the form step "economic_capacities" of the co-traitant "80245139601003"
    And I fill in the "draft_note" field with "Corrigé par le mandataire"
    And I click on "Sauvegarder en brouillon"
    Then I should be on the grouping dashboard
    And the co-traitant "80245139601003" should have status "En cours"
    And "contact@menuiseries-loire.fr" should receive the email "Votre candidature a été modifiée"
    When I visit the form step "summary" of the co-traitant "80245139601003"
    And I click on "Candidature terminée - Transmettre au mandataire"
    Then the co-traitant "80245139601003" should have status "Complété"

  Scenario: The co-traitant is told even when the mandataire leaves without saving a draft
    Given the co-traitant "80245139601003" has transmitted their form
    And the market asks for a text field "draft_note" in the "economic_capacities" step
    When I visit the grouping dashboard
    And I edit the form of the co-traitant "80245139601003"
    And I visit the form step "economic_capacities" of the co-traitant "80245139601003"
    And I fill in the "draft_note" field with "Corrigé par le mandataire"
    And I go on to the next step of the form
    And I visit the grouping dashboard
    Then "contact@menuiseries-loire.fr" should not receive the email "Votre candidature a été modifiée"
    When the edit session of the mandataire is over
    Then "contact@menuiseries-loire.fr" should receive the email "Votre candidature a été modifiée"

  Scenario: The co-traitant is not told when the mandataire only goes through their form
    Given the co-traitant "80245139601003" has transmitted their form
    When I visit the grouping dashboard
    And I edit the form of the co-traitant "80245139601003"
    And I visit the form step "market_information" of the co-traitant "80245139601003"
    And I go on to the next step of the form
    And the edit session of the mandataire is over
    Then "contact@menuiseries-loire.fr" should not receive the email "Votre candidature a été modifiée"

  Scenario: The mandataire transmits the form on behalf of the co-traitant
    When I visit the grouping dashboard
    And I edit the form of the co-traitant "80245139601003"
    And I visit the form step "summary" of the co-traitant "80245139601003"
    And I click on "Candidature terminée - Transmettre au mandataire"
    Then I should be on the grouping dashboard
    And the co-traitant "80245139601003" should have status "Complété"
    And "mandataire@example.com" should not receive the email "Un co-traitant a complété son formulaire"
    And "contact@menuiseries-loire.fr" should receive the email "Votre formulaire a été complété par le mandataire"
