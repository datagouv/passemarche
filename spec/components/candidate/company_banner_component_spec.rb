# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Candidate::CompanyBannerComponent, type: :component do
  let(:grouping) { create(:grouping) }
  let(:public_market) { grouping.public_market }

  before { allow(SiretValidator).to receive(:valid?).and_return(true) }

  context 'when the mandataire fills in the form of a co_traitant' do
    let(:market_application) do
      create(:market_application, public_market:, siret: '45198231400018', application_mode: :groupement)
    end

    before do
      create(:grouping_member, :co_traitant, grouping:, siret: '45198231400018', company_name: 'Menuiserie de Loire SARL',
        market_application:)
    end

    it 'names the co_traitant and shows its SIRET' do
      render_inline(described_class.new(access: build(:market_application_access, :delegated, market_application:)))

      expect(page).to have_css('.fr-notice__title', text: 'Formulaire de candidature du co-traitant :')
      expect(page).to have_text('Menuiserie de Loire SARL')
      expect(page).to have_text('SIRET : 451 982 314 00018')
    end
  end

  context 'when a candidate fills in a solo application' do
    let(:market_application) { create(:market_application, public_market:, siret: '45198231400018', application_mode: :solo) }
    let(:access) { build(:market_application_access, market_application:) }

    it 'shows the company name found by the INSEE and the SIRET' do
      social_reason = create(:market_attribute, :text_input, api_name: 'insee', api_key: 'social_reason')
      create(:market_attribute_response_text_input, market_application:, market_attribute: social_reason,
        value: { 'text' => 'Atlantique Bâtiment SAS' })

      render_inline(described_class.new(access:))

      expect(page).to have_css('.fr-notice__title', text: 'Formulaire de candidature de votre entreprise :')
      expect(page).to have_text('Atlantique Bâtiment SAS')
      expect(page).to have_text('SIRET : 451 982 314 00018')
    end

    it 'shows only the SIRET while the company name is not known yet' do
      render_inline(described_class.new(access:))

      expect(page).to have_css('.fr-notice__title', text: 'Formulaire de candidature de votre entreprise :')
      expect(page).to have_text('SIRET : 451 982 314 00018')
    end
  end

  context 'when a member of a grouping fills in their own part' do
    it 'stays hidden' do
      render_inline(described_class.new(access: build(:market_application_access, market_application: grouping.mandataire_market_application)))

      expect(page).not_to have_css('.fr-notice')
    end
  end

  it 'stays hidden outside of the candidate forms' do
    render_inline(described_class.new(access: nil))

    expect(page).not_to have_css('.fr-notice')
  end
end
