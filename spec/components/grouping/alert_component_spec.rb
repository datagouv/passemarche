# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Grouping::AlertComponent, type: :component do
  it 'renders a DSFR alert with its title and its text' do
    render_inline(described_class.new(type: :warning, title: 'Votre candidature est tronquée')) { 'Le mandataire a retiré un lot.' }

    expect(page).to have_css('.fr-alert.fr-alert--warning h3.fr-alert__title', text: 'Votre candidature est tronquée')
    expect(page).to have_css('.fr-alert p', text: 'Le mandataire a retiré un lot.')
  end

  it 'renders the small variant without title' do
    render_inline(described_class.new(type: :info)) { 'Des informations supplémentaires vous seront demandées.' }

    expect(page).to have_css('.fr-alert.fr-alert--info.fr-alert--sm')
    expect(page).to have_no_css('.fr-alert__title')
  end

  it 'renders an action below the text' do
    render_inline(described_class.new(type: :info, title: 'Le mandataire a rouvert la candidature du groupement')) do |alert|
      alert.with_action { 'Modifier ma candidature' }
      'Vous pouvez modifier votre candidature.'
    end

    expect(page).to have_css('.fr-alert div', text: 'Modifier ma candidature')
  end
end
