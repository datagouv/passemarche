# frozen_string_literal: true

# @label Edit Locked Modal Component
# @logical_path grouping
class Grouping::EditLockedModalComponentPreview < Lookbook::Preview
  # @label Vue par le mandataire
  def seen_by_the_mandataire
    render(Grouping::EditLockedModalComponent.new(member: Grouping::PreviewData.co_traitant_member,
      dashboard_application: Grouping::PreviewData.mandataire_market_application, market_with_lots: false))
  end

  # @label Vue par le co-traitant
  def seen_by_the_co_traitant
    member = Grouping::PreviewData.co_traitant_member

    render(Grouping::EditLockedModalComponent.new(member:, dashboard_application: member.market_application,
      market_with_lots: false))
  end
end
