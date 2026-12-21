# frozen_string_literal: true

class Shared::ScopeLegendComponentPreview < Lookbook::Preview
  def all_scopes
    render(Shared::ScopeLegendComponent.new(scopes: %i[commun services works supplies]))
  end

  def works_only
    render(Shared::ScopeLegendComponent.new(scopes: %i[commun works]))
  end

  def plain_badges
    render(Shared::ScopeLegendComponent.new(scopes: %i[commun services works supplies], plain_badges: true))
  end
end
