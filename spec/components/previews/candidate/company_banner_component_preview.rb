# frozen_string_literal: true

# @label Company Banner Component
# @logical_path candidate
class Candidate::CompanyBannerComponentPreview < Lookbook::Preview
  # @label Mandataire remplissant le formulaire d'un co-traitant
  def delegated
    member = Grouping::PreviewData.co_traitant_member
    access = MarketApplicationAccess.new(user: User.new, market_application: member.market_application, role: :delegated)

    render(Candidate::CompanyBannerComponent.new(access:))
  end

  # @label Candidature seule, raison sociale pas encore récupérée
  def solo_without_company_name
    market_application = MarketApplication.new(siret: '45198231400018', application_mode: :solo)
    access = MarketApplicationAccess.new(user: User.new, market_application:, role: :own)

    render(Candidate::CompanyBannerComponent.new(access:))
  end
end
