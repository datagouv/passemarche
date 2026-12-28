# frozen_string_literal: true

module Candidate
  class LotSelectionModePresenter
    def initialize(market_application, submitted_lot_modes: nil, pending_lots_change: nil)
      @market_application = market_application
      @submitted_lot_modes = submitted_lot_modes
      @pending_lots_change = pending_lots_change
      @solo_application = market_application.solo? ? market_application : market_application.mixte_solo_counterpart
      @groupement_application = market_application.groupement? ? market_application : market_application.mixte_groupement_counterpart
    end

    def requires_solo_and_groupement?
      @solo_application.present?
    end

    def lots_by_type_sorted
      @lots_by_type_sorted ||= public_market.lots.ordered
        .includes(:market_type, :platform_market_type)
        .group_by(&:effective_market_type)
    end

    def mode_for(lot)
      return @submitted_lot_modes.fetch(lot.id.to_s, 'none').to_s if @submitted_lot_modes

      mode_by_lot_id.fetch(lot.id) { default_mode_for }
    end

    def submitted_grouping_notice
      grouping = @groupement_application&.mandataire_grouping
      return unless grouping&.reopened?

      { date: I18n.l(grouping.last_submitted_at.to_date), deadline: I18n.l(public_market.deadline, format: '%d/%m/%Y à %H:%M') }
    end

    def confirmation_pending?
      @pending_lots_change.present?
    end

    def confirmation_paragraphs
      I18n.t("candidate.lot_selection_modes.confirmation_modal.body.#{@pending_lots_change.modal_case}")
    end

    def confirmation_params
      { lot_modes: @submitted_lot_modes.to_h, confirmed: 1 }
    end

    private

    attr_reader :market_application

    def public_market
      @public_market ||= market_application.public_market
    end

    def mode_by_lot_id
      @mode_by_lot_id ||= begin
        modes = {}
        @solo_application&.lot_ids&.each { |id| modes[id] = 'solo' }
        @groupement_application&.lot_ids&.each { |id| modes[id] = 'groupement' }
        modes
      end
    end

    def default_mode_for
      mode_by_lot_id.any? ? 'none' : 'groupement'
    end
  end
end
