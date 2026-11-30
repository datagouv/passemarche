# frozen_string_literal: true

module MarketInformationLotsConcern
  def public_market_lots = @public_market_lots ||= public_market.lots.ordered.to_a

  def public_market_has_lots? = public_market_lots.any?

  def market_information_lots = lots_locked? ? selected_lots : public_market_lots

  def market_information_lots_title
    I18n.t(lots_locked? ? 'candidate.shared.application_lot_name' : 'candidate.shared.lot_name')
  end
end
