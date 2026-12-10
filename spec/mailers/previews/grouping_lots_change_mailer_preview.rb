# frozen_string_literal: true

class GroupingLotsChangeMailerPreview < ActionMailer::Preview
  def lots_removed
    preview(:lots_removed)
  end

  def typology_removed
    preview(:typology_removed)
  end

  def no_lot_left
    preview(:no_lot_left)
  end

  def lot_added
    preview(:lot_added)
  end

  def new_typology
    preview(:new_typology, legal_type: :solidaire)
  end

  def solidaire_lot_added
    preview(:lot_added, legal_type: :solidaire)
  end

  private

  def preview(impact, legal_type: %i[conjoint conjoint_mandataire_solidaire])
    grouping_member = GroupingMember.co_traitant.joins(:grouping).where(groupings: { legal_type: }).order(id: :desc).first ||
                      raise("No co_traitant GroupingMember in a #{Array(legal_type).join(' or ')} grouping found to preview this mailer.")

    GroupingLotsChangeMailer.changed(grouping_member, impact.to_s, grouping_member.public_market.lots.ordered.limit(2).ids)
  end
end
