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

  it 'renders a smaller text below the title when asked' do
    render_inline(described_class.new(type: :info, title: 'Le mandataire a rouvert la candidature du groupement', small_text: true)) do
      'Vous pouvez modifier votre candidature.'
    end

    expect(page).to have_css('.fr-alert__title', text: 'Le mandataire a rouvert la candidature du groupement')
    expect(page).to have_css('.fr-alert p.fr-text--sm', text: 'Vous pouvez modifier votre candidature.')
  end
end
