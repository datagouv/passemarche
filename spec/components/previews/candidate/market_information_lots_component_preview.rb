# frozen_string_literal: true

class Candidate::MarketInformationLotsComponentPreview < Lookbook::Preview
  CONSULTATION_LOT_LABELS = ['Lot 1 - Travaux', 'Lot 2 - Services', 'Lot 3 - Fournitures'].freeze

  def some_lots
    render_with(application_lot_labels: ['Lot 1 - Travaux', 'Lot 3 - Fournitures'])
  end

  def every_lot
    render_with(application_lot_labels: CONSULTATION_LOT_LABELS)
  end

  def locked_by_platform
    render_with(application_lot_labels: ['Lot 2 - Services'], lots_locked: true)
  end

  def many_lots
    labels = (1..8).map { |number| "Lot #{number} - Travaux" }
    render Candidate::MarketInformationLotsComponent.new(
      consultation_lot_labels: labels,
      application_lot_labels: labels.first(6)
    )
  end

  private

  def render_with(application_lot_labels:, lots_locked: false)
    render Candidate::MarketInformationLotsComponent.new(
      consultation_lot_labels: CONSULTATION_LOT_LABELS,
      application_lot_labels:,
      lots_locked:
    )
  end
end
