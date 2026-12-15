# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Grouping screens once reopened', type: :request do
  let(:public_market) { create(:public_market, :completed) }
  let(:mandataire_application) { create(:market_application, public_market:, siret: '73282932000074', application_mode: :groupement) }
  let(:grouping) do
    create(:grouping, public_market:, mandataire_market_application: mandataire_application, legal_type: :conjoint,
      last_submitted_at: Time.zone.local(2026, 4, 8, 10))
  end
  let(:co_traitant_application) { create(:market_application, public_market:, siret: '80245139601003', application_mode: :groupement) }
  let!(:co_traitant) do
    create(:grouping_member, :co_traitant, grouping:, market_application: co_traitant_application,
      siret: co_traitant_application.siret, status: :transmitted, invitation_token: 'reopened-token',
      invitation_token_created_at: 2.days.ago)
  end

  before do
    allow(SiretValidator).to receive(:valid?).and_return(true)
    allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(true)
    grouping.mandataire_grouping_member.update!(status: :transmitted)
  end

  def body_text
    Nokogiri::HTML(response.body).text
  end

  context 'when signed in as the mandataire' do
    before { sign_in_as_candidate(create(:user), mandataire_application) }

    it 'says a change is in progress while a member edits its application' do
      co_traitant.update!(status: :in_progress)

      get grouping_dashboard_candidate_market_application_path(mandataire_application.identifier)

      expect(body_text).to include('Modification en cours')
      expect(body_text).to include('La candidature soumise le 08/04 reste valable')
    end

    it 'does not say a change is in progress while nobody edits anything' do
      get grouping_dashboard_candidate_market_application_path(mandataire_application.identifier)

      expect(body_text).not_to include('Modification en cours')
      expect(body_text).to include('Aucune modification pour le moment')
      expect(body_text).to include('La candidature soumise le 08/04 reste valable')
    end

    it 'asks to submit again once the changes are completed' do
      co_traitant.update!(status: :completed)

      get grouping_dashboard_candidate_market_application_path(mandataire_application.identifier)

      expect(body_text).to include('Des modifications n’ont pas encore été soumises à l’acheteur')
    end

    it 'asks to submit the changes of a member even when another member has not finished' do
      co_traitant.update!(status: :completed)
      create(:grouping_member, :co_traitant, grouping:, siret: '41816609600069', invitation_token: 'late-token',
        invitation_token_created_at: 1.day.ago)

      get grouping_dashboard_candidate_market_application_path(mandataire_application.identifier)

      expect(body_text).to include('Des modifications n’ont pas encore été soumises à l’acheteur')
      expect(body_text).not_to include('Aucune modification pour le moment')
    end

    it 'reminds the submission on the lot selection screen' do
      create(:lot, public_market:)

      get lot_selection_mode_candidate_market_application_path(mandataire_application.identifier)

      expect(body_text).to include('La candidature du groupement a été soumise le 08/04/2026')
    end

    it 'tells the new application replaces the previous one once submitted again' do
      grouping.update!(submitted_at: Time.current, submission_mode: :full)

      get grouping_submission_candidate_market_application_path(mandataire_application.identifier)

      expect(body_text).to include('La nouvelle candidature a été transmise !')
      expect(body_text).to include('Elle remplace celle du 08/04/2026.')
      expect(body_text).not_to include('L’ancienne n’est plus disponible.')
      expect(body_text).to include('Vos co-traitants sont prévenus et ne peuvent plus modifier leur candidature.')
    end
  end

  context 'when signed in as the co-traitant' do
    before { sign_in_as_candidate(create(:user), co_traitant_application) }

    it 'tells the co-traitant it can edit its application again' do
      get grouping_dashboard_candidate_market_application_path(co_traitant_application.identifier)

      expect(body_text).to include('Le mandataire a rouvert la candidature du groupement')
      expect(body_text).to include('Transmise')
    end

    it 'shows the reopening alert with a small text and no edit button, as in the mockup' do
      get grouping_dashboard_candidate_market_application_path(co_traitant_application.identifier)

      alert = Nokogiri::HTML(response.body).at_css('.fr-alert', text: 'Le mandataire a rouvert la candidature du groupement')
      expect(alert.at_css('p.fr-text--sm')).to be_present
      expect(alert.at_css('a')).to be_nil
    end

    it 'no longer says it can edit its application once the deadline has passed' do
      public_market.update_column(:deadline, 1.day.ago)

      get grouping_dashboard_candidate_market_application_path(co_traitant_application.identifier)

      expect(body_text).not_to include('Le mandataire a rouvert la candidature du groupement')
    end
  end
end
