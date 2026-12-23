Feature: The mandataire changes the lots after inviting the co-traitants

  As a mandataire of a grouping
  I want to remove or add lots after inviting my co-traitants
  So that I adjust the application without starting over, knowing what changes for each co-traitant

  Background:
    Given the groupement feature flag is enabled
    And a multi-type public market with lots exists
    And a candidate starts a new application for the multi-type market
    And the grouping composition is already confirmed

  @javascript
  Scenario: Removing a lot leaves the co-traitant with lots of the same typology (CA-1)
    Given the co-traitant transmitted its part on the lots "Lot 1 - Gros œuvre, Lot 2 - Charpente"
    When I remove the lot "Lot 2 - Charpente" from the groupement and confirm
    Then I should be on the grouping dashboard
    And the co-traitant "80245139601003" should have status "Transmis au mandataire"
    And the co-traitant should receive the email "Les lots de votre groupement ont été modifiés"
    When the co-traitant visits its grouping dashboard
    Then my declared lots should show the badge "lots modifiés"
    And I should see "La liste des lots a été modifiée par le mandataire le"

  @javascript
  Scenario: Removing the only lot of a co-traitant asks it to choose another one (CA-3)
    Given the co-traitant transmitted its part on the lots "Lot 3 - Prestations SI"
    When I remove the lot "Lot 3 - Prestations SI" from the groupement and confirm
    Then the co-traitant "80245139601003" should have status "À compléter"
    And I should see "Lots retirés le"
    And the co-traitant should receive the email "Action requise : choisissez un nouveau lot"
    When the co-traitant visits its grouping dashboard
    Then I should see "Vous n’avez plus de lot dans cette candidature"
    And my declared lots should show the badge "Aucun lot"

  @javascript
  Scenario: Putting back the only lot of a co-traitant gives it back, the co-traitant transmits again (CA-3)
    Given the co-traitant transmitted its part on the lots "Lot 3 - Prestations SI"
    When I remove the lot "Lot 3 - Prestations SI" from the groupement and confirm
    And I put the lot "Lot 3 - Prestations SI" back in the groupement
    Then the co-traitant "80245139601003" should have status "À compléter"
    And the co-traitant should still have lot "Lot 3 - Prestations SI"
    When the co-traitant visits its grouping dashboard
    Then I should not see "Vous n’avez plus de lot dans cette candidature"
    And I should see "Compléter ma candidature"

  @javascript
  Scenario: Adding a lot to a conjoint grouping proposes it as new to every co-traitant (CA-4)
    Given the groupement only covered the lots "Lot 1 - Gros œuvre, Lot 2 - Charpente" when the co-traitants were invited
    And the co-traitant transmitted its part on the lots "Lot 1 - Gros œuvre"
    When I visit the lot selection mode step
    And I set lot "Lot 3 - Prestations SI" to "groupement"
    And I click on "Continuer"
    Then I should be on the grouping dashboard
    And the co-traitant "80245139601003" should have status "Transmis au mandataire"
    And the co-traitant should receive the email "Un lot a été ajouté à votre groupement"
    When the co-traitant follows the button "Voir les lots" of the email "Un lot a été ajouté à votre groupement"
    Then the lot "Lot 3 - Prestations SI" should carry the new badge
