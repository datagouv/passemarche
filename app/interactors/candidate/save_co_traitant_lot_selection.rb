# frozen_string_literal: true

module Candidate
  class SaveCoTraitantLotSelection < ApplicationInteractor
    delegate :market_application, :lot_ids, to: :context

    def call
      saved = following_lots_change? ? market_application.with_grouping_lock { save_lots } : market_application.with_grouping_edit_lock { save_lots }
      context.fail!(message: I18n.t('candidate.market_applications.grouping_locked_error')) unless saved
    end

    private

    def member
      market_application.grouping_member
    end

    def following_lots_change?
      member.done? || member.status_to_complete?
    end

    def save_lots
      lots_changed = requested_lot_ids != market_application.lot_ids.sort
      type_codes_before = market_application.applicable_market_type_codes
      market_application.update_declared_lots!(lot_ids)
      member.update!(lots_reviewed_at: Time.current)
      follow_own_lots_change(type_codes_before, lots_changed)
      true
    end

    def follow_own_lots_change(type_codes_before, lots_changed)
      member.follow_own_lots_change!(type_codes_before:, type_codes_after: market_application.applicable_market_type_codes, lots_changed:)
    end

    def requested_lot_ids
      Array(lot_ids).map(&:to_i).sort
    end
  end
end
