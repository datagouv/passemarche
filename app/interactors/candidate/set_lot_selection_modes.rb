# frozen_string_literal: true

module Candidate
  class SetLotSelectionModes < ApplicationInteractor
    delegate :market_application, :lot_modes, to: :context

    def call
      assign_applications

      return fail_groupement_application_not_found if groupement_application.blank?
      return fail_invalid_lot_ids unless valid_lot_ids?
      return fail_incomplete_selection unless selection_complete?
      return fail_platform_lots_locked unless platform_lots_kept?

      fail_grouping_locked unless groupement_application.with_grouping_edit_lock { update_locked_applications }
    end

    private

    delegate :solo_application, :groupement_application, to: :context

    def update_locked_applications
      locked_co_traitant_applications = co_traitant_applications.each(&:lock!)
      groupement_application.lock!
      context.lots_change = lots_change
      members_to_complete = lots_change&.members_to_complete || []

      update_applications(locked_co_traitant_applications)
      members_to_complete.each(&:mark_to_complete!)
      true
    end

    def update_applications(co_traitant_applications)
      previous_groupement_lot_ids = groupement_application.lot_ids

      solo_application&.update!(lot_ids: solo_lot_ids)
      groupement_application.update!(lot_ids: groupement_lot_ids)
      remove_lots_from_co_traitants(co_traitant_applications, previous_groupement_lot_ids - groupement_lot_ids)

      [solo_application, groupement_application].compact.reject(&:part_of_grouping?).each(&:purge_inapplicable_data!)
    end

    def lots_change
      return if grouping.nil?

      @lots_change ||= grouping.lots_change(groupement_lot_ids:, solo_lot_ids:)
    end

    def grouping
      @grouping ||= groupement_application.mandataire_grouping
    end

    def remove_lots_from_co_traitants(co_traitant_applications, removed_lot_ids)
      return if removed_lot_ids.empty?

      removed_lots = Lot.where(id: removed_lot_ids)

      co_traitant_applications.each do |co_traitant_application|
        co_traitant_application.lots.delete(removed_lots)
      end
    end

    def co_traitant_applications
      return [] if grouping.nil?

      grouping.grouping_members.co_traitant.includes(:market_application).filter_map(&:market_application)
    end

    def assign_applications
      context.solo_application = market_application.solo? ? market_application : market_application.solo_counterpart
      context.groupement_application = market_application.groupement? ? market_application : market_application.groupement_counterpart
    end

    def solo_lot_ids
      lot_modes.select { |_id, mode| mode.to_s == 'solo' }.keys.map(&:to_i)
    end

    def groupement_lot_ids
      lot_modes.select { |_id, mode| mode.to_s == 'groupement' }.keys.map(&:to_i)
    end

    def selection_complete?
      return groupement_lot_ids.any? if solo_application.blank?

      solo_lot_ids.any? && groupement_lot_ids.any?
    end

    def platform_lots_kept?
      return true unless [groupement_application, solo_application].compact.any?(&:lots_locked?)

      current_lot_ids = groupement_application.lot_ids + (solo_application&.lot_ids || [])
      (solo_lot_ids + groupement_lot_ids).sort == current_lot_ids.sort
    end

    def valid_lot_ids?
      known_ids = market_application.public_market.lots.pluck(:id)
      lot_modes.keys.map(&:to_i).all? { |id| known_ids.include?(id) }
    end

    def fail_groupement_application_not_found
      context.fail!(errors: { base: [I18n.t('candidate.validations.groupement_application_not_found')] })
    end

    def fail_invalid_lot_ids
      context.fail!(errors: { lot_ids: [I18n.t('candidate.validations.lot_ids_invalid')] })
    end

    def fail_incomplete_selection
      context.fail!(errors: { base: [I18n.t('candidate.validations.lot_selection_mode_incomplete')] })
    end

    def fail_grouping_locked
      context.fail!(errors: { base: [I18n.t('candidate.market_applications.grouping_locked_error')] })
    end

    def fail_platform_lots_locked
      context.fail!(errors: { base: [I18n.t('candidate.validations.platform_lots_locked')] })
    end
  end
end
