# frozen_string_literal: true

@scope_legend
Feature: Légende des badges de typologie
  En tant qu'acheteur ou candidat
  Je veux comprendre les badges « Commun », « Travaux », « Services » et « Fournitures »
  Afin de savoir à quels lots s'applique chaque justificatif

  Scenario: CA-2 - La synthèse de configuration acheteur explique les badges affichés
    Given an authorized and active editor exists with credentials "test_editor_id" and "test_editor_secret"
    And a "supplies" market type exists with mandatory fields
    And a completed but non-published market with multi-type lots exists for the current editor
    And the completed market requires a mandatory motif d'exclusion for works only
    When I visit the summary page for the completed market
    Then the scope legend explains the "commun" badge
    And the scope legend does not explain the "works" badge

  Scenario: Le récapitulatif candidat explique les badges de chaque type sélectionné
    Given a multi-type public market with scope attributes exists
    And a candidate starts an application with one lot of each type
    When the candidate visits the summary step
    Then the scope legend explains the "commun" badge
    And the scope legend explains the "works" badge
    And the scope legend explains the "services" badge
    And the scope legend does not explain the "supplies" badge

  Scenario: Aucune légende quand le candidat ne sélectionne qu'un seul type de lot
    Given a multi-type public market with scope attributes exists
    And a candidate starts an application with only a works lot
    When the candidate visits the summary step
    Then there is no scope legend
