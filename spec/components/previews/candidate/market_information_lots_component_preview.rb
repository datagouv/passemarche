# frozen_string_literal: true

class Candidate::MarketInformationLotsComponentPreview < Lookbook::Preview
  LOTS = [
    { label: 'Lot 1 - Travaux', name: 'Gros œuvre et maçonnerie' },
    { label: 'Lot 2 - Services', name: 'Nettoyage des locaux' },
    { label: 'Lot 3 - Fournitures', name: 'Mobilier de bureau' }
  ].freeze

  def some_lots
    render_with(application_lot_items: LOTS.values_at(0, 2))
  end

  def every_lot
    render_with(application_lot_items: LOTS)
  end

  def locked_by_platform
    render_with(application_lot_items: LOTS.values_at(1), lots_locked: true)
  end

  def long_lot_name
    render_with(application_lot_items: [
      { label: 'Lot 1 - Travaux',
        name: 'Travaux de réhabilitation thermique et de mise en accessibilité des bâtiments scolaires du secteur nord' }
    ])
  end

  def unbreakable_lot_name
    render_with(application_lot_items: [
      { label: 'Lot 1 - Travaux', name: 'TRAVAUX_REHABILITATION_THERMIQUE_BATIMENTS_SCOLAIRES_SECTEUR_NORD_2027' }
    ])
  end

  def many_lots
    lots = (1..8).map { |number| { label: "Lot #{number} - Travaux", name: "Bâtiment #{number}" } }
    render Candidate::MarketInformationLotsComponent.new(
      consultation_lot_labels: lots.pluck(:label),
      application_lot_items: lots.first(6)
    )
  end

  private

  def render_with(application_lot_items:, lots_locked: false)
    render Candidate::MarketInformationLotsComponent.new(
      consultation_lot_labels: LOTS.pluck(:label),
      application_lot_items:,
      lots_locked:
    )
  end
end
