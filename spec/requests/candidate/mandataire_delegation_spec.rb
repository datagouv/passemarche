# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Mandataire filling in the form of a co_traitant', type: :request do
  let(:public_market) { create(:public_market, :completed) }
  let(:mandataire_user) { create(:user, email: 'mandataire@example.com') }
  let(:mandataire_application) do
    create(:market_application, public_market:, siret: '73282932000074', application_mode: :groupement)
  end
  let(:grouping) { create(:grouping, public_market:, mandataire_market_application: mandataire_application) }
  let(:co_traitant_application) do
    create(:market_application, public_market:, siret: '80245139600021', application_mode: :groupement)
  end
  let!(:co_traitant) do
    create(:grouping_member, :co_traitant, grouping:, siret: '80245139600021', email: 'contact@cotraitant.fr',
      market_application: co_traitant_application, invitation_token: 'token', invitation_token_created_at: Time.current)
  end
  let(:mandataire_dashboard_path) { grouping_dashboard_candidate_market_application_path(mandataire_application.identifier) }
  let(:identifier) { co_traitant_application.identifier }
  let!(:email_attribute) do
    create(:market_attribute, :email, key: 'identite_entreprise_contact_email', category_key: 'identite_entreprise',
      subcategory_key: 'identite_entreprise_contact', public_markets: [public_market])
  end

  before do
    allow(SiretValidator).to receive(:valid?).and_return(true)
    allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(true)
    sign_in_as_candidate(mandataire_user, mandataire_application)
  end

  describe 'the form steps' do
    it 'opens the form of the co_traitant' do
      get step_candidate_market_application_path(identifier, :market_information)

      expect(response).to have_http_status(:ok)
      expect(response.body).not_to include(I18n.t('candidate.sessions.new.title'))
    end

    it 'reminds on every step whose form the mandataire is filling in' do
      co_traitant.update!(company_name: 'Menuiserie de Loire SARL')

      get step_candidate_market_application_path(identifier, :market_information)

      expect(response.body).to include('Formulaire de candidature du co-traitant :', 'Menuiserie de Loire SARL')
    end

    it 'pre-fills the contact email with the co_traitant email, not the mandataire one' do
      get step_candidate_market_application_path(identifier, :identite_entreprise_contact)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include('contact@cotraitant.fr')
      expect(response.body).not_to include('mandataire@example.com')
    end

    it 'moves a co_traitant who never started to in progress' do
      patch step_candidate_market_application_path(identifier, :market_information), headers: edit_session_headers(co_traitant_application)

      expect(co_traitant.reload).to be_status_in_progress
    end

    it 'never attaches the co_traitant application to the mandataire' do
      patch step_candidate_market_application_path(identifier, :market_information), headers: edit_session_headers(co_traitant_application)

      expect(flash[:alert]).to be_nil
      expect(co_traitant_application.reload.user).to be_nil
    end

    it 'brings the mandataire back to their dashboard after saving a draft' do
      patch step_candidate_market_application_path(identifier, :identite_entreprise_contact), params: { draft: '1' }, headers: edit_session_headers(co_traitant_application)

      expect(response).to redirect_to(mandataire_dashboard_path)
    end

    it 'brings the mandataire back to their dashboard after transmitting the form' do
      patch step_candidate_market_application_path(identifier, :summary), headers: edit_session_headers(co_traitant_application)

      expect(response).to redirect_to(mandataire_dashboard_path)
      expect(co_traitant.reload).to be_status_completed
    end

    it 'brings the mandataire back to their dashboard once the grouping is submitted' do
      grouping.update!(submitted_at: Time.current, submission_mode: :partial)

      get step_candidate_market_application_path(identifier, :market_information)

      expect(response).to redirect_to(mandataire_dashboard_path)
    end

    it 'brings the mandataire back to their dashboard once the deadline is passed' do
      public_market.update_column(:deadline, 1.day.ago)

      get step_candidate_market_application_path(identifier, :market_information)

      expect(response).to redirect_to(mandataire_dashboard_path)
    end
  end

  describe 'the lot selection' do
    before { create(:lot, public_market:) }

    it 'opens the lot selection of the co_traitant' do
      get lot_selection_candidate_market_application_path(identifier)

      expect(response).to have_http_status(:ok)
      expect(response.body).not_to include(I18n.t('candidate.sessions.new.title'))
    end
  end

  describe 'the pages reserved to the co_traitant' do
    it 'sends the mandataire back to their dashboard without signing them out' do
      get grouping_dashboard_candidate_market_application_path(identifier)

      expect(response).to redirect_to(mandataire_dashboard_path)

      get mandataire_dashboard_path

      expect(response).to have_http_status(:ok)
    end

    it 'keeps the synchronisation retry of the co_traitant out of reach' do
      expect { post retry_sync_candidate_market_application_path(identifier) }
        .not_to have_enqueued_job(MarketApplicationWebhookJob)

      expect(response).to redirect_to(mandataire_dashboard_path)
    end

    it 'keeps the sync status of the co_traitant out of reach' do
      get candidate_sync_status_path(identifier)

      expect(response).to redirect_to(mandataire_dashboard_path)
    end
  end

  describe 'another candidate' do
    it 'cannot open the form of the co_traitant' do
      other_application = create(:market_application, public_market:, siret: '35600000000048')
      sign_in_as_candidate(create(:user), other_application)

      get step_candidate_market_application_path(identifier, :market_information)

      expect(response.body).to include(I18n.t('candidate.sessions.new.title'))
    end
  end
end
