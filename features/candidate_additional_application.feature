# frozen_string_literal: true

@candidate_additional_application
Feature: Candidater dans l'autre mode après une première candidature
  En tant que candidat
  Je veux pouvoir candidater en groupement après une candidature individuelle, et inversement
  Afin de multiplier mes chances sans toucher à la candidature déjà déposée

  Background:
    Given the groupement feature flag is enabled
    And an authorized and active editor exists with credentials "test_editor_id" and "test_editor_secret"
    And I have a valid access token
    And un marché public ouvert existe avec des attributs

  Scenario: Candidater en groupement après une candidature individuelle (CA-1)
    Given le candidat "candidat@example.com" a transmis une candidature individuelle
    When l'éditeur recontacte Passe Marché pour le même SIRET sans préciser de mode
    Then l'éditeur reçoit l'adresse de l'aiguillage
    When le candidat ouvre l'adresse reçue et se connecte
    Then I should see "Vous avez déjà candidaté à cette consultation"
    And I should see "Candidature individuelle"
    When I click "Candidater dans un nouveau groupement"
    Then le candidat est dans le parcours d'une nouvelle candidature en groupement
    And la candidature individuelle reste transmise et intacte

  Scenario: Modifier sa candidature individuelle depuis l'aiguillage
    Given le candidat "candidat@example.com" a transmis une candidature individuelle
    When l'éditeur recontacte Passe Marché pour le même SIRET sans préciser de mode
    Then la candidature individuelle reste transmise et intacte
    When le candidat ouvre l'adresse reçue et se connecte
    And I click "Modifier ma candidature individuelle"
    Then la candidature individuelle est rouverte et le candidat la reprend

  Scenario: Pas de modification de l'individuelle sans passer par l'éditeur
    Given le candidat "candidat@example.com" a transmis une candidature individuelle
    When le candidat ouvre l'aiguillage et se connecte
    Then I should not see "Modifier ma candidature individuelle"

  Scenario: L'éditeur demande un groupement, l'individuelle reste transmise (CA-2)
    Given le candidat "candidat@example.com" a transmis une candidature individuelle
    When l'éditeur demande une candidature en groupement pour le même SIRET
    Then la réponse API est un succès
    And une candidature en groupement distincte est créée, avec l'entreprise mandataire
    And la candidature individuelle reste transmise et intacte

  Scenario: Candidater seul après une candidature en groupement (CA-5)
    Given le candidat "candidat@example.com" est mandataire d'un groupement
    When l'éditeur recontacte Passe Marché pour le même SIRET sans préciser de mode
    Then l'éditeur reçoit l'adresse de l'aiguillage
    When le candidat ouvre l'adresse reçue et se connecte
    Then I should see "Candidature en groupement"
    When I click "Candidater seul"
    Then le candidat est dans le parcours d'une nouvelle candidature individuelle
    And le groupement n'a pas changé

  Scenario: Plus de nouvelle candidature après la date limite (RG8)
    Given le candidat "candidat@example.com" a transmis une candidature individuelle
    And la date limite du marché est dépassée
    When le candidat ouvre l'aiguillage et se connecte
    Then I should see "Vous avez déjà candidaté à cette consultation"
    And I should not see "Démarrer une nouvelle candidature"
