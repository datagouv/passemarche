# frozen_string_literal: true

class GroupingLotsChange
  REMOVAL_IMPACTS = %i[no_lot_left typology_removed lots_removed].freeze

  attr_reader :grouping, :impacts

  def initialize(grouping, groupement_lot_ids:, solo_lot_ids: [])
    @grouping = grouping
    @previous_lot_ids = grouping.mandataire_market_application.lot_ids
    @groupement_lot_ids = groupement_lot_ids.map(&:to_i)
    @solo_lot_ids = solo_lot_ids.map(&:to_i)
    @member_lot_ids = {}
    @impacts = co_traitants.index_with { |member| impact_for(member) }.compact
  end

  def confirmation_required?
    return false unless grouping.composition_confirmed?
    return true if impacts.values.intersect?(REMOVAL_IMPACTS)
    return false if impacts.empty?

    grouping.reopened?
  end

  def modal_case
    return after_submission_modal_case if grouping.reopened?
    return :switched_to_solo if switched_to_solo?

    REMOVAL_IMPACTS.find { |impact| impacts.value?(impact) }
  end

  def lots_concerning(member)
    return added_lots unless REMOVAL_IMPACTS.include?(impacts[member])

    lots_by_id.values_at(*(@member_lot_ids[member] & removed_lot_ids)).compact
  end

  def members_to_complete
    return [] unless grouping.composition_confirmed?

    impacts.select { |_member, impact| impact == :no_lot_left }.keys.select(&:started?)
  end

  def removal_for?(member)
    @member_lot_ids.fetch(member, []).intersect?(removed_lot_ids)
  end

  def lost_type_codes_for(member)
    return [] unless removal_for?(member)

    previous_ids = @member_lot_ids[member]
    remaining_ids = remaining_lot_ids(previous_ids)
    return type_codes_for(previous_ids) if remaining_ids.empty?

    type_codes_for(previous_ids) - type_codes_for(remaining_ids)
  end

  def reason_to_complete(member)
    impacts[member] == :no_lot_left ? :lots_removed : :lot_added
  end

  private

  def removed_lot_ids
    @previous_lot_ids - @groupement_lot_ids
  end

  def added_lot_ids
    @groupement_lot_ids - @previous_lot_ids
  end

  def added_lots
    lots_by_id.values_at(*added_lot_ids).compact
  end

  def after_submission_modal_case
    return :after_submission_removal if impacts.values.intersect?(REMOVAL_IMPACTS)

    :after_submission_addition
  end

  def impact_for(member)
    previous_ids = @member_lot_ids[member] = member_lot_ids(member)
    return removal_impact(previous_ids, remaining_lot_ids(previous_ids)) if previous_ids.intersect?(removed_lot_ids)

    :lot_added if added_lot_ids.any?
  end

  def removal_impact(previous_ids, remaining_ids)
    return :no_lot_left if remaining_ids.empty?

    new_codes?(remaining_ids, previous_ids) ? :typology_removed : :lots_removed
  end

  def remaining_lot_ids(previous_ids)
    previous_ids - removed_lot_ids
  end

  def member_lot_ids(member)
    member.market_application&.lot_ids || []
  end

  def switched_to_solo?
    removed_lot_ids.any? && (removed_lot_ids - @solo_lot_ids).empty? && impacts.values.intersect?(REMOVAL_IMPACTS)
  end

  def new_codes?(from_lot_ids, to_lot_ids)
    (type_codes_for(to_lot_ids) - type_codes_for(from_lot_ids)).any?
  end

  def type_codes_for(lot_ids)
    lot_types = lots_by_id.values_at(*lot_ids).compact.map(&:effective_market_type)
    grouping.public_market.applicable_market_type_codes_for(lot_types)
  end

  def co_traitants
    grouping.grouping_members.co_traitant.includes(market_application: :lots).select(&:invitation_sent?)
  end

  def lots_by_id
    @lots_by_id ||= grouping.public_market.lots.includes(:market_type, :platform_market_type).index_by(&:id)
  end
end
