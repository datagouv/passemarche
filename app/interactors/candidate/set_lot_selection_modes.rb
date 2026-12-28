# frozen_string_literal: true

module Candidate
  class SetLotSelectionModes < ApplicationInteractor
    delegate :market_application, :lot_modes, :confirmed, :access, to: :context

    def call
      assign_applications
      validate_selection

      applied = groupement_application.with_grouping_edit_lock(by_mandataire:, starts_part: false) { update_locked_applications }
      fail_confirmation_required if context.confirmation_required
      fail_grouping_locked unless applied
    end

    private

    delegate :solo_application, :groupement_application, to: :context

    def validate_selection
      fail_groupement_application_not_found if groupement_application.blank?
      fail_invalid_lot_ids unless valid_lot_ids?
      fail_solo_mode_unavailable if solo_lot_ids.any? && solo_application.blank?
      fail_incomplete_selection unless selection_complete?
      fail_platform_lots_locked unless platform_lots_kept?
    end

    def update_locked_applications
      co_traitant_members.each { |member| member.market_application.lock! }
      groupement_application.lock!
      members_to_complete = prepare_lots_change
      previous_groupement_lot_ids = groupement_application.lot_ids

      update_applications(previous_groupement_lot_ids)
      record_lots_change(members_to_complete)
      restore_lots_to_co_traitants(groupement_lot_ids - previous_groupement_lot_ids)
      true
    end

    def record_lots_change(members_to_complete)
      lots_change = context.lots_change
      return if lots_change.nil?

      lots_change.impacts.each_key do |member|
        member.record_lots_change!(removal: lots_change.removal_for?(member), lost_type_codes: lots_change.lost_type_codes_for(member))
      end
      members_to_complete.each { |member| member.mark_to_complete!(reason: lots_change.reason_to_complete(member)) }
      (lots_change.impacts.keys - members_to_complete).each(&:restore_status_if_back_to_known_typologies!)
    end

    def prepare_lots_change
      context.lots_change = build_lots_change
      hold_for_confirmation if !confirmed && context.lots_change&.confirmation_required?
      context.lots_change&.members_to_complete || []
    end

    def update_applications(previous_groupement_lot_ids)
      solo_application&.update!(lot_ids: solo_lot_ids)
      groupement_application.update!(lot_ids: groupement_lot_ids)
      withdraw_lots_from_co_traitants(previous_groupement_lot_ids - groupement_lot_ids)

      [solo_application, groupement_application].compact.reject(&:part_of_grouping?).each(&:purge_inapplicable_data!)
    end

    def build_lots_change
      grouping&.reload&.lots_change(groupement_lot_ids:, solo_lot_ids:)
    end

    def hold_for_confirmation
      context.confirmation_required = true
      raise ActiveRecord::Rollback
    end

    def fail_confirmation_required
      context.fail!(confirmation_required: true)
    end

    def grouping
      @grouping ||= groupement_application.mandataire_grouping
    end

    def withdraw_lots_from_co_traitants(removed_lot_ids)
      return if removed_lot_ids.empty?

      co_traitant_members.each { |member| member.withdraw_lots!(removed_lot_ids) }
    end

    def restore_lots_to_co_traitants(added_lot_ids)
      return if added_lot_ids.empty?

      load_co_traitant_members.each { |member| member.restore_withdrawn_lots!(added_lot_ids) }
    end

    def co_traitant_members
      @co_traitant_members ||= load_co_traitant_members
    end

    def load_co_traitant_members
      return [] if grouping.nil?

      grouping.grouping_members.co_traitant.includes(:market_application).select(&:market_application)
    end

    def assign_applications
      context.solo_application = market_application.solo? ? market_application : market_application.mixte_solo_counterpart
      context.groupement_application = market_application.groupement? ? market_application : market_application.mixte_groupement_counterpart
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

    def fail_solo_mode_unavailable
      context.fail!(errors: { lot_ids: [I18n.t('candidate.validations.lot_mode_solo_unavailable')] })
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

    def by_mandataire
      access.delegated?
    end
  end
end
