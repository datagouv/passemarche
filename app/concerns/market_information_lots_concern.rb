# frozen_string_literal: true

module MarketInformationLotsConcern
  def public_market_lots = @public_market_lots ||= public_market.lots.ordered.includes(:market_type, :platform_market_type).to_a

  def public_market_has_lots? = public_market_lots.any?

  def consultation_lot_labels = public_market_lots.map { |lot| lot_display_label(lot) }

  def application_lot_items = selected_lots.map { |lot| { label: lot_display_label(lot), name: lot.name } }
end
