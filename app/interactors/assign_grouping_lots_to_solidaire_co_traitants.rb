# frozen_string_literal: true

class AssignGroupingLotsToSolidaireCoTraitants < ApplicationInteractor
  WHODUNNIT = 'migration:assign_solidaire_co_traitant_lots'

  delegate :created_before, to: :context

  def call
    context.fail!(message: 'created_before is required') if created_before.blank?
    context.assigned_count = 0

    PaperTrail.request(whodunnit: WHODUNNIT) do
      co_traitant_applications_never_given_lots.find_each { |application| assign_grouping_lots(application) }
    end
  end

  private

  def co_traitant_applications_never_given_lots
    MarketApplication
      .joins(grouping_member: :grouping)
      .merge(GroupingMember.co_traitant)
      .merge(Grouping.legal_type_solidaire)
      .where(created_at: ...created_before)
      .where.missing(:market_application_lots)
      .where.not(id: applications_with_lots_history)
  end

  def applications_with_lots_history
    PaperTrail::Version.where(item_type: 'MarketApplicationLot').select(:market_application_id)
  end

  def assign_grouping_lots(application)
    application.grouping_member.grouping.with_lock do
      application.lock!
      scope_lot_ids = application.groupement_scope_lots.ids
      next if scope_lot_ids.empty? || application.lots.exists?

      application.lot_ids = scope_lot_ids
      context.assigned_count += 1
    end
  end
end
