# frozen_string_literal: true

class Shared::ScopeLegendComponent < ViewComponent::Base
  ORDERED_SCOPES = %i[commun services works supplies].freeze

  def initialize(scopes:, plain_badges: false)
    @scopes = ORDERED_SCOPES & Array(scopes).map(&:to_sym)
    @plain_badges = plain_badges
  end

  attr_reader :scopes

  def render?
    scopes.any?
  end

  def badge_partial
    @plain_badges ? 'buyer/public_markets/scope_tags_pdf' : 'buyer/public_markets/scope_tags'
  end

  def explanation(scope)
    t("shared.scope_legend.explanations.#{scope}")
  end
end
