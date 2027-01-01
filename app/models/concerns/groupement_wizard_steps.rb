# frozen_string_literal: true

module GroupementWizardSteps
  extend ActiveSupport::Concern

  POST_APPLICATION_MODE_STEPS = %i[lot_selection_mode grouping_legal_type grouping_composition].freeze

  def application_mode_choice_required?
    FeatureFlags::Groupement.enabled? && application_mode.nil?
  end

  def grouping_legal_type_choice_required?
    return false if completed?

    FeatureFlags::Groupement.enabled? && groupement? &&
      Grouping.joins(:mandataire_market_application).exists?(legal_type: nil, market_applications: { id: })
  end

  def already_mandataire_elsewhere?
    Grouping
      .joins(:mandataire_market_application)
      .where(public_market:, market_applications: { siret: })
      .where.not(market_applications: { id: })
      .exists?
  end

  def grouping_composition_choice_required?
    return false unless FeatureFlags::Groupement.enabled? && groupement?

    grouping = mandataire_grouping
    return false if grouping.nil? || grouping.legal_type.nil?

    !grouping.composition_confirmed?
  end

  def mixte_groupement_counterpart
    return nil if groupement?

    MarketApplication.joins(grouping_member: :grouping)
      .merge(GroupingMember.mandataire)
      .merge(Grouping.where(mixte: true))
      .where(public_market:, siret:, user_id:, application_mode: :groupement)
      .where.not(id:)
      .first
  end

  def mixte_solo_counterpart
    solo_counterpart if mixte_grouping?
  end

  def mixte_grouping?
    !!mandataire_grouping&.mixte?
  end

  def part_of_grouping?
    grouping_member.present?
  end

  def co_traitant_of_grouping?
    !!grouping_member&.co_traitant?
  end

  def mandataire_of_grouping?
    !!grouping_member&.mandataire?
  end

  def grouping_submitted?
    !!grouping_member&.grouping&.submitted?
  end

  def startable_application_modes
    return [] unless public_market.open?

    modes = []
    modes << 'solo' unless MarketApplication.exists?(public_market_id:, siret:, application_mode: :solo)
    modes << 'groupement' unless GroupingMember.mandataire.exists?(public_market_id:, siret:)
    modes
  end

  def mandataire_grouping
    Grouping.joins(:mandataire_market_application).find_by(market_applications: { id: })
  end

  def confirmed_mandataire_grouping_application
    grouping_application = mixte_groupement_counterpart || self
    grouping = grouping_application.mandataire_grouping
    return nil if grouping.nil? || !grouping.composition_confirmed?

    grouping_application
  end

  def confirmed_co_traitant_grouping_application
    grouping = grouping_member&.grouping
    return nil if grouping.nil? || !grouping.composition_confirmed?

    self
  end

  def lot_selection_mode_choice_required?
    return false if completed?
    return false if grouping_member&.co_traitant?
    return false unless lot_selection_mode_applicable?

    solo = mixte_solo_counterpart
    return lot_ids.empty? if solo.nil?

    solo.lot_ids.empty? || lot_ids.empty?
  end

  def lot_selection_mode_applicable?
    FeatureFlags::Groupement.enabled? && groupement? && public_market.lots.any?
  end

  def groupement_scope_lots
    mandataire_application = grouping_member&.grouping&.mandataire_market_application
    mandataire_application&.lots || Lot.none
  end

  def declared_lots
    solidaire_co_traitant? ? groupement_scope_lots : lots
  end

  def solidaire_co_traitant?
    !!grouping_member&.co_traitant? && grouping_member.grouping.legal_type_solidaire?
  end

  def next_required_wizard_step
    return nil unless FeatureFlags::Groupement.enabled?
    return [self, :application_mode] if application_mode_choice_required?

    target = mixte_groupement_counterpart || self
    step = POST_APPLICATION_MODE_STEPS.find { |candidate| target.public_send(:"#{candidate}_choice_required?") }
    step ? [target, step] : nil
  end

  def step_after_application_mode
    target = mixte_groupement_counterpart || self
    return [target, target.step_after_company_identification] unless target.groupement?
    return [target, :lot_selection_mode] if target.public_market.lots.any?

    [target, :grouping_legal_type]
  end

  def company_identification_required?
    return false if FeatureFlags::Groupement.enabled?

    !groupement?
  end

  def lot_selection_editable?
    !lots_locked? && !solidaire_co_traitant? && !lots_distributed_by_mode?
  end

  def lots_distributed_by_mode?
    lot_selection_mode_application&.mandataire_of_grouping? || false
  end

  def lot_selection_mode_application
    return @lot_selection_mode_application if defined?(@lot_selection_mode_application)

    @lot_selection_mode_application = groupement? ? self : mixte_groupement_counterpart
  end

  def lots_changed_by_platform?
    lots_changed_by_platform_at.present?
  end

  def step_after_company_identification
    return :api_data_recovery_status unless lot_selection_editable?
    return :lot_selection if public_market.lots.any?

    :api_data_recovery_status
  end
end
