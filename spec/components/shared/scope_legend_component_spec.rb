# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Shared::ScopeLegendComponent, type: :component do
  it 'renders nothing without scopes' do
    render_inline(described_class.new(scopes: []))

    expect(page).to have_no_css('.scope-legend')
  end

  it 'renders the title and one explanation per scope' do
    render_inline(described_class.new(scopes: %i[commun works]))

    expect(page).to have_css('.scope-legend', text: 'Lots concernés par chaque justificatif')
    expect(page).to have_css('.scope-legend__row', count: 2)
    expect(page).to have_text('Justificatif exigé pour tout type de lot du marché')
    expect(page).to have_text('Justificatif spécifique exigé pour les lots de type « travaux »')
  end

  it 'only lists the scopes present in the document' do
    render_inline(described_class.new(scopes: %i[commun works]))

    expect(page).to have_no_text('« services »')
    expect(page).to have_no_text('« fournitures »')
  end

  it 'orders scopes as commun, services, travaux, fournitures whatever the input order' do
    render_inline(described_class.new(scopes: %i[supplies works commun services]))

    labels = page.all('.scope-legend__row .scope-legend__badge').map { |cell| cell.text.strip }
    expect(labels).to eq(%w[Commun Services Travaux Fournitures])
  end

  it 'ignores scopes without an explanation' do
    render_inline(described_class.new(scopes: %i[defense]))

    expect(page).to have_no_css('.scope-legend')
  end

  it 'renders coloured badges by default' do
    render_inline(described_class.new(scopes: %i[works]))

    expect(page).to have_css('.scope-legend__badge .market-type-badge', text: 'Travaux')
  end

  it 'renders plain badges when asked, like the configuration summary PDF' do
    render_inline(described_class.new(scopes: %i[commun works], plain_badges: true))

    expect(page).to have_css('.scope-legend__badge .fr-badge', text: 'Commun')
    expect(page).to have_css('.scope-legend__badge .fr-badge', text: 'Travaux')
    expect(page).to have_no_css('.market-type-badge')
  end
end
