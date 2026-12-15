# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Candidate::GroupingReopenings', type: :request do
  let(:public_market) { create(:public_market, :completed) }
  let(:mandataire_application) { create(:market_application, public_market:, siret: '73282932000074', application_mode: :groupement) }
  let(:grouping) { create(:grouping, public_market:, mandataire_market_application: mandataire_application) }
  let(:user) { create(:user) }

  before do
    allow(SiretValidator).to receive(:valid?).and_return(true)
    allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(true)
    create(:grouping_member, :co_traitant, grouping:, status: :transmitted, invitation_token_created_at: 2.days.ago)
    grouping.update!(submitted_at: Time.zone.local(2026, 4, 8, 10), submission_mode: :full, sync_status: :sync_completed)
    sign_in_as_candidate(user, mandataire_application)
  end

  describe 'GET /grouping_reopening' do
    it 'reminds that the submitted application remains valid and offers to edit it' do
      get grouping_reopening_candidate_market_application_path(mandataire_application.identifier)

      body = Nokogiri::HTML(response.body).text
      expect(body).to include('La candidature soumise le 08/04/2026 reste valable')
      expect(body).to include(I18n.t('candidate.grouping_reopening.application_title'))
    end

    it 'does not call valid a submission the platform never received' do
      grouping.update!(sync_status: :sync_failed)

      get grouping_reopening_candidate_market_application_path(mandataire_application.identifier)

      body = Nokogiri::HTML(response.body).text
      expect(body).to include('l’acheteur ne l’a pas reçue')
      expect(body).not_to include('reste valable')
    end

    it 'keeps valid the previous submission when the platform never received the latest one' do
      grouping.update!(sync_status: :sync_failed, last_submitted_at: Time.zone.local(2026, 4, 1, 10))

      get grouping_reopening_candidate_market_application_path(mandataire_application.identifier)

      body = Nokogiri::HTML(response.body).text
      expect(body).to include('L’envoi de la dernière candidature à la plateforme de marché a échoué')
      expect(body).to include('Celle soumise le 01/04/2026 reste valable')
    end

    it 'goes back to the dashboard when the grouping is not submitted' do
      grouping.update!(submitted_at: nil)

      get grouping_reopening_candidate_market_application_path(mandataire_application.identifier)

      expect(response).to redirect_to(grouping_dashboard_candidate_market_application_path(mandataire_application.identifier))
    end
  end

  describe 'POST /grouping_reopening' do
    it 'reopens the grouping and goes back to the dashboard' do
      post grouping_reopening_candidate_market_application_path(mandataire_application.identifier)

      expect(response).to redirect_to(grouping_dashboard_candidate_market_application_path(mandataire_application.identifier))
      expect(grouping.reload).to be_reopened
    end

    it 'says why when the deadline passed while the mandataire was on the screen' do
      public_market.update_column(:deadline, 1.minute.ago)

      post grouping_reopening_candidate_market_application_path(mandataire_application.identifier)

      expect(response).to redirect_to(grouping_dashboard_candidate_market_application_path(mandataire_application.identifier))
      expect(flash[:alert]).to eq(I18n.t('candidate.grouping_reopening.market_closed'))
      expect(grouping.reload).not_to be_reopened
    end
  end

  describe 'the submitted dashboard' do
    it 'offers to edit the application before the deadline' do
      get grouping_dashboard_candidate_market_application_path(mandataire_application.identifier)

      expect(response.body).to include(grouping_reopening_candidate_market_application_path(mandataire_application.identifier))
    end

    it 'does not offer to edit the application while the submission is being sent to the platform' do
      grouping.update!(sync_status: :sync_processing)

      get grouping_dashboard_candidate_market_application_path(mandataire_application.identifier)

      expect(response.body).not_to include(grouping_reopening_candidate_market_application_path(mandataire_application.identifier))
    end
  end
end
