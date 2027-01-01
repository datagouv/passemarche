# frozen_string_literal: true

class MarketApplicationLotsHistory
  def initialize(market_application, since:)
    @market_application = market_application
    @since = since
  end

  def added_lot_ids
    lot_ids_whose_events_start_and_end_with('create')
  end

  def removed_lot_ids
    lot_ids_whose_events_start_and_end_with('destroy')
  end

  def present_added_lot_ids
    events_by_lot_id.select { |_lot_id, events| events.last == 'create' }.keys
  end

  private

  def lot_ids_whose_events_start_and_end_with(event)
    events_by_lot_id.select { |_lot_id, events| events.first == event && events.last == event }.keys
  end

  def events_by_lot_id
    @events_by_lot_id ||= versions.group_by { |version| lot_id_of(version) }.transform_values { |lot_versions| lot_versions.map(&:event) }
  end

  def versions
    return [] if @since.nil?

    @versions ||= PaperTrail::Version
      .where(item_type: 'MarketApplicationLot', market_application_id: @market_application.id)
      .where(created_at: @since..)
      .merge(PaperTrail::Version.where(whodunnit: nil).or(PaperTrail::Version.where.not(whodunnit: AssignGroupingLotsToSolidaireCoTraitants::WHODUNNIT)))
      .order(:id)
      .to_a
  end

  def lot_id_of(version)
    version.event == 'create' ? version.changeset['lot_id'].last : version.reify.lot_id
  end
end
