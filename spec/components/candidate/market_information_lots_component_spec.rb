# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Candidate::MarketInformationLotsComponent, type: :component do
  let(:consultation_lot_labels) { ['Lot 1 - Travaux', 'Lot 2 - Services', 'Lot 3 - Fournitures'] }
  let(:application_lot_items) do
    [
      { label: 'Lot 1 - Travaux', name: 'Gros œuvre' },
      { label: 'Lot 3 - Fournitures', name: 'Mobilier de bureau' }
    ]
  end
  let(:lots_locked) { false }

  before do
    render_inline(described_class.new(consultation_lot_labels:, application_lot_items:, lots_locked:))
  end

  it 'lists every lot of the consultation with its count' do
    expect(page).to have_text(I18n.t('candidate.market_information_lots.consultation_title', count: 3))
    within('.market-information-lots__consultation') do
      expect(page).to have_css('.fr-badge', count: 3)
    end
  end

  it 'highlights the lots the candidate applies to with their count' do
    within('.market-information-lots__application') do
      expect(page).to have_text(I18n.t('candidate.market_information_lots.application_title', count: 2))
      expect(page).to have_css('.fr-badge', text: 'Lot 1 - Travaux')
      expect(page).to have_css('.fr-badge', text: 'Lot 3 - Fournitures')
      expect(page).to have_no_css('.fr-badge', text: 'Lot 2 - Services')
    end
  end

  it 'names each lot the candidate applies to next to its badge' do
    within('.market-information-lots__application') do
      expect(page.all('li').map { |item| item.text.squish })
        .to eq(['Lot 1 - Travaux Gros œuvre', 'Lot 3 - Fournitures Mobilier de bureau'])
    end
  end

  it 'keeps the consultation list to badges only' do
    within('.market-information-lots__consultation') do
      expect(page).to have_no_css('.market-information-lots__lot-name')
    end
  end

  it 'names each list of lots after its title' do
    expect(page).to have_css('ul[aria-labelledby="market-information-lots-consultation-title"] .fr-badge', count: 3)
    expect(page).to have_css('ul[aria-labelledby="market-information-lots-application-title"] .fr-badge', count: 2)
    expect(page).to have_css('#market-information-lots-application-title',
      text: I18n.t('candidate.market_information_lots.application_title', count: 2))
  end

  it 'does not show the platform notice' do
    expect(page).to have_no_text(I18n.t('shared.platform_lots_notices.locked'))
  end

  context 'when the platform transmitted the lots' do
    let(:lots_locked) { true }

    it 'keeps both lists and tells the candidate where to change the lots' do
      expect(page).to have_css('.market-information-lots__consultation .fr-badge', count: 3)
      expect(page).to have_css('.market-information-lots__application .fr-badge', count: 2)
      expect(page).to have_text(I18n.t('shared.platform_lots_notices.locked'))
    end
  end
end
