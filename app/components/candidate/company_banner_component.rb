# frozen_string_literal: true

class Candidate::CompanyBannerComponent < ViewComponent::Base
  def initialize(access:)
    @access = access
  end

  def render?
    return false if @access.nil?

    @access.delegated? || !@access.market_application.part_of_grouping?
  end

  private

  def label
    t(@access.delegated? ? 'co_traitant_label' : 'own_company_label', scope: 'candidate.company_banner')
  end

  def company_name
    return @access.edited_member.company_name.presence if @access.delegated?

    @access.market_application.declared_company_name
  end

  def formatted_siret
    siret = @access.delegated? ? @access.edited_member.siret : @access.market_application.siret
    siret.gsub(/\A(\d{3})(\d{3})(\d{3})(\d{5})\z/, '\1 \2 \3 \4')
  end
end
