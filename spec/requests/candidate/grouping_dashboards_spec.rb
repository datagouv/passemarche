# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Candidate::GroupingDashboards', type: :request do
  let(:editor) { create(:editor) }
  let(:public_market) { create(:public_market, :completed, editor:) }
  let(:siret) { '73282932000074' }
  let(:mandataire_application) { create(:market_application, public_market:, siret:, application_mode: :groupement) }
  let(:grouping) { create(:grouping, public_market:, mandataire_market_application: mandataire_application) }
  let(:user) { create(:user, email: 'mandataire@example.com') }

  let(:invited_co_traitant) do
    create(:grouping_member, :co_traitant, grouping:, siret: '80245139600098', invitation_token: 'seed-token',
      invitation_token_created_at: Time.current)
  end

  before do
    allow(SiretValidator).to receive(:valid?).and_return(true)
    allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(true)
    invited_co_traitant
  end

  describe 'GET #show' do
    context 'when signed in as the mandataire' do
      before { sign_in_as_candidate(user, mandataire_application) }

      it 'returns ok' do
        get grouping_dashboard_candidate_market_application_path(mandataire_application.identifier)

        expect(response).to have_http_status(:ok)
      end

      it 'offers to complete its application when a lots change asks for it' do
        grouping.mandataire_grouping_member.update!(status: :to_complete)

        get grouping_dashboard_candidate_market_application_path(mandataire_application.identifier)

        expect(response).to have_http_status(:ok)
        expect(response.body).to include('À compléter', 'Compléter ma candidature')
      end

      it "links the mandataire's edit action to the lot selection when the market has lots" do
        create(:lot, public_market:)
        grouping.mandataire_grouping_member.update!(status: :in_progress)

        get grouping_dashboard_candidate_market_application_path(mandataire_application.identifier)

        expect(response.body).to include(
          lot_selection_candidate_market_application_path(mandataire_application.identifier)
        )
        expect(response.body).not_to include(
          step_candidate_market_application_path(mandataire_application.identifier, :summary)
        )
      end

      it "links the mandataire's edit action to the first form step when the market has no lots" do
        grouping.mandataire_grouping_member.update!(status: :in_progress)

        get grouping_dashboard_candidate_market_application_path(mandataire_application.identifier)

        expect(response.body).to include(
          step_candidate_market_application_path(mandataire_application.identifier, :market_information)
        )
        expect(response.body).not_to include(
          lot_selection_candidate_market_application_path(mandataire_application.identifier)
        )
      end
    end

    context 'when the composition has not been confirmed yet (no co_traitant invited)' do
      let(:grouping_without_composition) do
        create(:grouping, public_market:, mandataire_market_application: create(
          :market_application, public_market:, siret: '80245139600099', application_mode: :groupement
        ))
      end

      before do
        sign_in_as_candidate(user, grouping_without_composition.mandataire_market_application)
      end

      it 'redirects straight to the grouping composition step' do
        get grouping_dashboard_candidate_market_application_path(
          grouping_without_composition.mandataire_market_application.identifier
        )

        expect(response).to redirect_to(
          grouping_composition_candidate_market_application_path(
            grouping_without_composition.mandataire_market_application.identifier
          )
        )
      end
    end

    context 'when the market_application is not linked to any grouping' do
      let(:solo_application) { create(:market_application, public_market:, siret: '80245139600021', application_mode: :solo) }

      before { sign_in_as_candidate(user, solo_application) }

      it 'redirects to the application mode choice step' do
        get grouping_dashboard_candidate_market_application_path(solo_application.identifier)

        expect(response).to redirect_to(
          application_mode_candidate_market_application_path(solo_application.identifier)
        )
      end
    end

    context 'when signed in as a co_traitant of the grouping (not mandataire)' do
      let(:co_traitant_application) do
        create(:market_application, public_market:, siret: '80245139600021', application_mode: :groupement)
      end
      let!(:co_traitant_member) do
        create(:grouping_member, :co_traitant, grouping:, siret: co_traitant_application.siret,
          market_application: co_traitant_application)
      end
      let(:co_traitant_user) { create(:user, email: 'cotraitant@example.com') }

      before { sign_in_as_candidate(co_traitant_user, co_traitant_application) }

      it 'returns ok' do
        get grouping_dashboard_candidate_market_application_path(co_traitant_application.identifier)

        expect(response).to have_http_status(:ok)
      end

      context 'when the mandataire removed the only lot of the co-traitant' do
        let(:removed_lot) { create(:lot, public_market:, name: 'Menuiseries') }
        let(:kept_lot) { create(:lot, public_market:, name: 'Peinture') }

        before do
          travel_to(2.days.ago) do
            mandataire_application.update!(lot_ids: [removed_lot.id, kept_lot.id])
            co_traitant_application.update!(lot_ids: [removed_lot.id])
          end
          grouping.update!(legal_type: :conjoint)
          co_traitant_member.update!(status: :completed, invitation_token_created_at: 1.day.ago)
          Candidate::SetLotSelectionModes.call(
            access: build(:market_application_access),
            market_application: mandataire_application, confirmed: true,
            lot_modes: { removed_lot.id.to_s => 'none', kept_lot.id.to_s => 'groupement' }
          )
        end

        it 'tells the co-traitant what changed and what to do' do
          get grouping_dashboard_candidate_market_application_path(co_traitant_application.identifier)

          body = Nokogiri::HTML(response.body).text
          expect(body).to include(I18n.t('candidate.grouping_dashboard.lots_alerts.no_lot_left.title'))
          expect(body).to include(I18n.t('candidate.grouping_dashboard.declared_lots_none'))
          expect(body).to include("Lots retirés le #{I18n.l(Date.current, format: :day_month)}.")
          expect(body).to include("La liste des lots a été modifiée par le mandataire le #{I18n.l(Date.current)}")
          expect(body).to include(I18n.t('candidate.grouping_dashboard.lot_tag_removed'))
        end
      end

      it 'does not offer editing the composition' do
        get grouping_dashboard_candidate_market_application_path(co_traitant_application.identifier)

        expect(response.body).not_to include(I18n.t('candidate.grouping_dashboard.edit_members'))
      end

      it 'does not offer submission actions' do
        get grouping_dashboard_candidate_market_application_path(co_traitant_application.identifier)

        expect(response.body).not_to include(I18n.t('candidate.grouping_dashboard.submit_full'))
      end

      context 'once the mandataire has submitted the grouping' do
        before do
          co_traitant_application.complete!
          co_traitant_member.update!(status: :completed)
          grouping.update!(submitted_at: Time.current, submission_mode: :full)
        end

        it 'tells the co_traitant that its application has been submitted, without any attestation' do
          get grouping_dashboard_candidate_market_application_path(co_traitant_application.identifier)

          expect(response.body).to include(I18n.t('candidate.grouping_dashboard.co_traitant_submission_done_title'))
          expect(response.body).not_to include('ttestation')
        end
      end
    end

    context 'when the groupement feature flag is disabled' do
      before do
        allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(false)
        sign_in_as_candidate(user, mandataire_application)
      end

      it 'returns not_found' do
        get grouping_dashboard_candidate_market_application_path(mandataire_application.identifier)

        expect(response).to have_http_status(:not_found)
      end
    end

    context 'when not authenticated' do
      it 'renders the sign in form' do
        get grouping_dashboard_candidate_market_application_path(mandataire_application.identifier)

        expect(response.body).to include('candidate')
      end
    end

    context 'when rendering the full page with members in every status' do
      before do
        lot = create(:lot, public_market:, name: 'Lot A')
        mandataire_application.lots << lot
        grouping.mandataire_grouping_member.update!(status: :completed)

        create(:grouping_member, :co_traitant, grouping:, siret: '80245139600021', email: 'a@example.com',
          status: :invited)
        to_prepare_app = create(:market_application, public_market:, application_mode: :groupement)
        create(:grouping_member, :co_traitant, grouping:, siret: '80245139600022', email: 'b@example.com',
          status: :to_prepare, market_application: to_prepare_app)
        in_progress_app = create(:market_application, public_market:, application_mode: :groupement)
        create(:grouping_member, :co_traitant, grouping:, siret: '80245139600023', email: 'c@example.com',
          status: :in_progress, market_application: in_progress_app)

        solo_application = create(:market_application, public_market:, siret:, application_mode: :solo)
        sign_in_as_candidate(user, mandataire_application)
        solo_application.update!(user:)
      end

      it 'renders every section without error' do
        get grouping_dashboard_candidate_market_application_path(mandataire_application.identifier)

        expect(response).to have_http_status(:ok)
        expect(response.body).to include('Lot A')
        expect(response.body).to include(I18n.t('candidate.grouping_dashboard.solo_application_title'))
        expect(response.body).to include(I18n.t('candidate.grouping_dashboard.status_invited'))
        expect(response.body).to include(I18n.t('candidate.grouping_dashboard.status_to_prepare'))
        expect(response.body).to include(I18n.t('candidate.grouping_dashboard.status_in_progress'))
      end
    end

    context 'when all members are completed' do
      before do
        grouping.mandataire_grouping_member.update!(status: :completed)
        invited_co_traitant.update!(status: :completed,
          market_application: create(:market_application, public_market:, application_mode: :groupement))
        sign_in_as_candidate(user, mandataire_application)
      end

      it 'shows the ready-to-submit banner' do
        get grouping_dashboard_candidate_market_application_path(mandataire_application.identifier)

        expect(response.body).to include(I18n.t('candidate.grouping_dashboard.submission_ready_title'))
      end
    end

    context 'when the grouping is already submitted' do
      before do
        grouping.mandataire_grouping_member.update!(status: :completed)
        invited_co_traitant.update!(status: :completed,
          market_application: create(:market_application, public_market:, application_mode: :groupement))
        grouping.submit!(mode: :full)
        sign_in_as_candidate(user, mandataire_application)
      end

      it 'shows the submitted banner instead of a submit button' do
        get grouping_dashboard_candidate_market_application_path(mandataire_application.identifier)

        expect(response.body).to include(I18n.t('candidate.grouping_dashboard.submission_done_title'))
        expect(response.body).not_to include(I18n.t('candidate.grouping_dashboard.submit_full'))
      end
    end

    context 'when a co_traitant has not joined yet (no market_application)' do
      before do
        create(:grouping_member, :co_traitant, grouping:, market_application: nil)
        sign_in_as_candidate(user, mandataire_application)
      end

      it 'shows "not provided" for their declared lots' do
        get grouping_dashboard_candidate_market_application_path(mandataire_application.identifier)

        expect(response.body).to include(I18n.t('candidate.grouping_dashboard.declared_lots_not_provided'))
      end
    end

    context 'when the market_application has lots with a market type' do
      let(:works_type) { create(:market_type, :works) }
      let(:lot) { create(:lot, public_market:, name: 'Lot travaux', market_type: works_type) }

      before do
        mandataire_application.lots << lot
        sign_in_as_candidate(user, mandataire_application)
      end

      it 'renders the lots in a table with their typology' do
        get grouping_dashboard_candidate_market_application_path(mandataire_application.identifier)

        rendered = Nokogiri::HTML(response.body)
        headers = rendered.css('.grouping-dashboard-lots-table th').map(&:text)

        expect(headers).to eq([
          I18n.t('candidate.grouping_dashboard.lots_table_lot'),
          I18n.t('candidate.grouping_dashboard.lots_table_typology'),
          I18n.t('candidate.grouping_dashboard.lots_table_name')
        ])
        expect(response.body).to include('Lot travaux')
        expect(response.body).to include(I18n.t('market_types.works'))
      end
    end
  end
end
