# frozen_string_literal: true

class Candidate::CoTraitantFormBannerComponent < ViewComponent::Base
  def initialize(access:)
    @access = access
  end

  def render?
    @access&.delegated? || false
  end

  private

  def co_traitant_name
    @access.edited_member.display_name
  end
end
