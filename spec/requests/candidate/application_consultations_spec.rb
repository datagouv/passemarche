# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Candidate::ApplicationConsultations', type: :request do
  let(:editor) { create(:editor) }
  let(:user) { create(:user) }
  let(:public_market) { create(:public_market, :completed, editor:) }
  let(:application) { create(:market_application, :completed, public_market:, user:) }

  before { allow(SiretValidator).to receive(:valid?).and_return(true) }

  describe 'GET /candidate/market_applications/:identifier/consultation' do
    context 'when not authenticated' do
      it 'renders the login form' do
        get consultation_candidate_market_application_path(application.identifier)

        expect(response).to have_http_status(:ok)
        expect(response.body).to include(I18n.t('candidate.sessions.new.title'))
      end
    end

    context 'when authenticated' do
      before { sign_in_as_candidate(user, application) }

      it 'returns ok' do
        get consultation_candidate_market_application_path(application.identifier)

        expect(response).to have_http_status(:ok)
      end

      it 'displays the market name' do
        get consultation_candidate_market_application_path(application.identifier)

        expect(response.body).to include(CGI.escapeHTML(public_market.name))
      end

      context 'when the application is not completed' do
        let(:application) { create(:market_application, public_market:, user:) }

        it 'redirects to the dashboard' do
          get consultation_candidate_market_application_path(application.identifier)

          expect(response).to redirect_to(candidate_dashboard_path)
        end
      end

      context 'when the application belongs to another user' do
        let(:other_user) { create(:user) }
        let(:other_application) { create(:market_application, :completed, public_market:, user: other_user) }

        it 'renders the login form' do
          get consultation_candidate_market_application_path(other_application.identifier)

          expect(response).to have_http_status(:ok)
          expect(response.body).to include(I18n.t('candidate.sessions.new.title'))
        end
      end
    end
  end

  describe 'GET consultation of an application of a grouping' do
    let(:mandataire_user) { create(:user) }
    let(:mandataire_application) do
      create(:market_application, public_market:, siret: '73282932000074', application_mode: :groupement, user: mandataire_user)
    end
    let(:grouping) { create(:grouping, public_market:, mandataire_market_application: mandataire_application) }
    let(:co_traitant_application) do
      create(:market_application, public_market:, siret: '80245139600021', application_mode: :groupement)
    end
    let!(:co_traitant) do
      create(:grouping_member, :co_traitant, grouping:, siret: '80245139600021', company_name: 'Menuiserie de Loire SARL',
        market_application: co_traitant_application, status: :in_progress, invitation_token: 'token',
        invitation_token_created_at: Time.current)
    end

    before { allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(true) }

    context 'when the mandataire reads the form of a co_traitant still in progress' do
      before { sign_in_as_candidate(mandataire_user, mandataire_application) }

      it 'shows it in read-only mode, under the co_traitant banner, with a way back to the dashboard' do
        get consultation_candidate_market_application_path(co_traitant_application.identifier)

        expect(response).to have_http_status(:ok)
        expect(response.body).to include('Formulaire de candidature du co-traitant :', 'Menuiserie de Loire SARL')
        expect(response.body).to include(grouping_dashboard_candidate_market_application_path(mandataire_application.identifier))
        expect(response.body).not_to include('Déposée le')
        expect(response.body).not_to include(I18n.t('candidate.market_applications.summary.submission_disclaimer'))
      end

      it 'leads the breadcrumb back to the dashboard of the grouping' do
        get consultation_candidate_market_application_path(co_traitant_application.identifier)

        breadcrumb = Nokogiri::HTML(response.body).at_css('nav.fr-breadcrumb')
        expect(breadcrumb.to_html).to include(grouping_dashboard_candidate_market_application_path(mandataire_application.identifier))
      end

      it 'never takes the edit lock' do
        get consultation_candidate_market_application_path(co_traitant_application.identifier)

        expect(edit_lock_holder(co_traitant_application)).to be_nil
      end

      it 'reads it even while someone else is editing it' do
        co_traitant_application.lock_edit!(create(:user))

        get consultation_candidate_market_application_path(co_traitant_application.identifier)

        expect(response).to have_http_status(:ok)
      end
    end

    context 'when the co_traitant reads their own form still in progress' do
      let(:co_traitant_user) { create(:user) }

      before { sign_in_as_candidate(co_traitant_user, co_traitant_application) }

      it 'shows it with a way back to their own dashboard' do
        get consultation_candidate_market_application_path(co_traitant_application.identifier)

        expect(response).to have_http_status(:ok)
        expect(response.body).to include(grouping_dashboard_candidate_market_application_path(co_traitant_application.identifier))
      end
    end
  end

  describe 'GET consultation of a solo application alongside a grouping' do
    let(:siret) { '73282932000074' }
    let(:solo_application) { create(:market_application, :completed, public_market:, siret:, application_mode: :solo, user:) }
    let(:mandataire_application) do
      create(:market_application, public_market:, siret:, application_mode: :groupement, user:)
    end

    let!(:grouping) { create(:grouping, public_market:, mandataire_market_application: mandataire_application) }

    before do
      allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(true)
      sign_in_as_candidate(user, solo_application)
    end

    it 'leads back to the candidate dashboard while the grouping composition is not confirmed' do
      get consultation_candidate_market_application_path(solo_application.identifier)

      expect(response).to have_http_status(:ok)
      expect(response.body).not_to include(grouping_dashboard_candidate_market_application_path(mandataire_application.identifier))
      expect(response.body).to include(I18n.t('candidate.application_consultations.back_to_dashboard'))
    end

    it 'leads back to the dashboard of the grouping once its composition is confirmed' do
      create(:grouping_member, :co_traitant, grouping:, siret: '80245139600021', invitation_token: 'token',
        invitation_token_created_at: Time.current)

      get consultation_candidate_market_application_path(solo_application.identifier)

      expect(response).to have_http_status(:ok)
      breadcrumb = Nokogiri::HTML(response.body).at_css('nav.fr-breadcrumb')
      expect(breadcrumb.to_html).to include(grouping_dashboard_candidate_market_application_path(mandataire_application.identifier))
      expect(response.body).to include(I18n.t('candidate.application_consultations.back_to_grouping_dashboard'))
    end
  end
end
