# frozen_string_literal: true

# @label Alert Component
# @logical_path grouping
class Grouping::AlertComponentPreview < Lookbook::Preview
  # @label With title
  def with_title
    render(Grouping::AlertComponent.new(type: :info, title: 'Votre candidature est tronquée')) do
      'Le mandataire a retiré un lot de type services du groupement.'
    end
  end

  # @label Small, without title
  def small
    render(Grouping::AlertComponent.new(type: :warning)) do
      'La liste des lots a été modifiée par le mandataire le 08/04/2026'
    end
  end

  # @label With an action
  def with_action
    render(Grouping::AlertComponent.new(type: :info, title: 'Le mandataire a rouvert la candidature du groupement')) do |alert|
      alert.with_action { '<a class="fr-btn fr-btn--sm fr-btn--secondary" href="#">Modifier ma candidature</a>'.html_safe }
      'Vous pouvez modifier votre candidature jusqu’à ce qu’il la soumette à nouveau.'
    end
  end
end
