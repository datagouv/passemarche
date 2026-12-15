Feature: The mandataire reopens the grouping application after submitting it

  As a mandataire of a grouping
  I want to edit the application after submitting it, until the deadline
  So that the buyer receives an up to date application without starting over

  Background:
    Given the groupement feature flag is enabled
    And a multi-type public market with lots exists
    And a candidate starts a new application for the multi-type market
    And the grouping composition is already confirmed
    And the groupement only covered the lots "Lot 1 - Gros œuvre, Lot 2 - Charpente" when the co-traitants were invited
    And the co-traitant transmitted its part on the lots "Lot 1 - Gros œuvre"
    And the mandataire transmitted its part and submitted the grouping

  @javascript
  Scenario: Reopening keeps every status and warns the co-traitants (CA-12)
    When I visit the grouping dashboard
    And I click on "Modifier la candidature"
    Then I should see "Modification de la candidature du groupement"
    And I should see "reste valable tant que vous n'en soumettez pas une nouvelle"
    When I click on "Modifier"
    Then I should be on the grouping dashboard
    And the co-traitant "80245139601003" should have status "Transmise"
    And the co-traitant should receive the email "Votre candidature peut à nouveau être modifiée"

  @javascript
  Scenario: Adding a lot after the submission asks for a confirmation (CA-12)
    Given the mandataire reopened the grouping
    When I visit the lot selection mode step
    Then I should see "La candidature du groupement a été soumise le"
    When I set lot "Lot 3 - Prestations SI" to "groupement"
    And I click on "Continuer"
    Then I should see "vous devrez soumettre à nouveau la candidature du groupement"
    When I confirm the lots change
    Then I should be on the grouping dashboard

  @javascript
  Scenario: The new submission replaces the previous one once every change is completed (CA-13)
    Given the editor has a working webhook configured
    And the mandataire reopened the grouping
    And the co-traitant is editing its application again
    When I visit the grouping dashboard
    Then I should see "Modification en cours"
    And the "Soumettre la candidature" button should be disabled
    Given the co-traitant transmitted its application again
    When I visit the grouping dashboard
    Then I should see "Des modifications n’ont pas encore été soumises à l’acheteur"
    When I click on "Soumettre la candidature"
    Then I should see "La nouvelle candidature a été transmise !"
    And the grouping should be submitted
    And the co-traitant "80245139601003" should be transmitted
