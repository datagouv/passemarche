# frozen_string_literal: true

module Candidate
  class SaveCoTraitantLotSelection < ApplicationInteractor
    delegate :market_application, :lot_ids, :access, to: :context

    def call
      saved = following_lots_change? ? save_following_lots_change : save_lot_selection
      context.fail!(message: I18n.t('candidate.market_applications.grouping_locked_error')) unless saved
    end

    private

    def save_lot_selection
      market_application.with_grouping_edit_lock(by_mandataire:) { save_lots }
    end

    def save_following_lots_change
      market_application.with_grouping_lock { save_lots }
    end

    def note_lots_change
      member.note_edit(by_mandataire:) if market_application.lot_ids.sort != lot_ids.sort
    end

    def member
      market_application.grouping_member
    end

    def following_lots_change?
      member.done? || member.status_to_complete?
    end

    def save_lots
      type_codes_before = market_application.applicable_market_type_codes
      note_lots_change
      market_application.update_declared_lots!(lot_ids)
      member.update!(lots_reviewed_at: Time.current)
      follow_own_lots_change(type_codes_before)
      true
    end

    def follow_own_lots_change(type_codes_before)
      member.follow_own_lots_change!(type_codes_before:, type_codes_after: market_application.applicable_market_type_codes)
    end

    def by_mandataire
      access.delegated?
    end
  end
end
