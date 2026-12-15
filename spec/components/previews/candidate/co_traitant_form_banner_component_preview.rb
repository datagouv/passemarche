# frozen_string_literal: true

# @label Co-traitant Form Banner Component
# @logical_path candidate
class Candidate::CoTraitantFormBannerComponentPreview < Lookbook::Preview
  # @label Mandataire remplissant le formulaire d'un co-traitant
  def delegated
    member = Grouping::PreviewData.co_traitant_member
    access = MarketApplicationAccess.new(user: User.new, market_application: member.market_application, role: :delegated)

    render(Candidate::CoTraitantFormBannerComponent.new(access:))
  end
end
