# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Company reminded on every screen of the form', type: :request do
  let(:public_market) { create(:public_market, :completed) }
  let(:user) { create(:user) }

  before do
    allow(SiretValidator).to receive(:valid?).and_return(true)
    allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(true)
  end

  context 'when a candidate fills in a solo application' do
    let(:market_application) { create(:market_application, public_market:, siret: '45198231400018', application_mode: :solo) }

    before { sign_in_as_candidate(user, market_application) }

    it 'reminds the company and its SIRET' do
      get step_candidate_market_application_path(market_application.identifier, :market_information)

      expect(response.body).to include('Formulaire de candidature de votre entreprise :', '451 982 314 00018')
    end
  end

  context 'when the mandataire fills in the form of a co_traitant' do
    let(:mandataire_application) do
      create(:market_application, public_market:, siret: '73282932000074', application_mode: :groupement)
    end
    let(:grouping) { create(:grouping, public_market:, mandataire_market_application: mandataire_application) }
    let(:co_traitant_application) do
      create(:market_application, public_market:, siret: '45198231400018', application_mode: :groupement)
    end

    before do
      create(:grouping_member, :co_traitant, grouping:, siret: '45198231400018', company_name: 'Menuiserie de Loire SARL',
        market_application: co_traitant_application, invitation_token: 'token', invitation_token_created_at: Time.current)
      sign_in_as_candidate(user, mandataire_application)
    end

    it 'names the co_traitant with its SIRET' do
      get step_candidate_market_application_path(co_traitant_application.identifier, :market_information)

      expect(response.body).to include('Formulaire de candidature du co-traitant :', 'Menuiserie de Loire SARL', '451 982 314 00018')
    end

    it 'shows nothing on the own part of the mandataire' do
      get step_candidate_market_application_path(mandataire_application.identifier, :market_information)

      expect(response.body).not_to include('Formulaire de candidature')
    end
  end
end
