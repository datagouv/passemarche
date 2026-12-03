# frozen_string_literal: true

module LotSelectionHelper
  def lots_edit_path(market_application)
    return lot_selection_mode_candidate_market_application_path(market_application.lot_selection_mode_application.identifier) if market_application.lots_distributed_by_mode?

    lot_selection_candidate_market_application_path(market_application.identifier, edit: 1) if market_application.lot_selection_editable?
  end
end
