# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Candidate::CoTraitantFormBannerComponent, type: :component do
  let(:grouping) { create(:grouping) }
  let(:market_application) do
    create(:market_application, public_market: grouping.public_market, siret: '80245139600021', application_mode: :groupement)
  end

  before do
    allow(SiretValidator).to receive(:valid?).and_return(true)
    create(:grouping_member, :co_traitant, grouping:, siret: '80245139600021', company_name: 'Menuiserie de Loire SARL',
      market_application:)
  end

  it 'names the co_traitant whose form the mandataire is filling in' do
    render_inline(described_class.new(access: build(:market_application_access, :delegated, market_application:)))

    expect(page).to have_css('.fr-notice--info .fr-notice__title', text: 'Formulaire de candidature du co-traitant :')
    expect(page).to have_css('.fr-notice--info .fr-notice__desc', text: 'Menuiserie de Loire SARL')
  end

  it 'stays hidden when the candidate fills in their own form' do
    render_inline(described_class.new(access: build(:market_application_access, market_application:)))

    expect(page).not_to have_css('.fr-notice')
  end

  it 'stays hidden outside of the candidate forms' do
    render_inline(described_class.new(access: nil))

    expect(page).not_to have_css('.fr-notice')
  end
end
