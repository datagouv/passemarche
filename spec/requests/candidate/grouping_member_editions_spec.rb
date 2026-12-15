# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Candidate::GroupingMemberEditions', type: :request do
  let(:public_market) { create(:public_market, :completed) }
  let(:mandataire_user) { create(:user) }
  let(:mandataire_application) do
    create(:market_application, public_market:, siret: '73282932000074', application_mode: :groupement)
  end
  let(:grouping) { create(:grouping, public_market:, mandataire_market_application: mandataire_application) }
  let!(:co_traitant) do
    create(:grouping_member, :co_traitant, grouping:, siret: '80245139600021', invitation_token: 'token',
      invitation_token_created_at: Time.current)
  end
  let(:dashboard_path) { grouping_dashboard_candidate_market_application_path(mandataire_application.identifier) }

  before do
    allow(SiretValidator).to receive(:valid?).and_return(true)
    allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(true)
    sign_in_as_candidate(mandataire_user, mandataire_application)
  end

  def start_edition(member = co_traitant)
    post grouping_member_edition_candidate_market_application_path(mandataire_application.identifier, member)
  end

  describe 'POST #create' do
    context 'when the co_traitant never opened their invitation' do
      it 'prepares their application and opens it like the co_traitant would' do
        start_edition

        application = co_traitant.reload.market_application
        expect(application).to be_present
        expect(response).to redirect_to(company_identification_candidate_market_application_path(application.identifier))
      end

      it 'lets the mandataire follow the redirection into the form' do
        start_edition
        follow_redirect!

        expect(response).to redirect_to(
          step_candidate_market_application_path(co_traitant.reload.market_application.identifier, :api_data_recovery_status)
        )
      end
    end

    context 'when the co_traitant already started on a market with lots' do
      it 'reopens their lot selection' do
        create(:lot, public_market:)
        application = create(:market_application, public_market:, siret: '80245139600021', application_mode: :groupement)
        co_traitant.update!(market_application: application, status: :in_progress)

        start_edition

        expect(response).to redirect_to(lot_selection_candidate_market_application_path(application.identifier))
      end
    end

    context 'when the grouping is already submitted' do
      it 'stays on the dashboard with an explanation' do
        grouping.update!(submitted_at: Time.current, submission_mode: :partial)

        start_edition

        expect(response).to redirect_to(dashboard_path)
        expect(flash[:alert]).to eq(I18n.t('candidate.market_applications.grouping_locked_error'))
      end
    end

    context 'when the composition of the grouping is not confirmed yet' do
      it 'creates nothing and sends the mandataire back to the composition' do
        co_traitant.update!(invitation_token_created_at: nil)

        start_edition

        expect(response).to redirect_to(grouping_composition_candidate_market_application_path(mandataire_application.identifier))
        expect(co_traitant.reload.market_application).to be_nil
      end
    end

    context 'when the member belongs to another grouping' do
      it 'refuses the edition' do
        other_application = create(:market_application, public_market:, siret: '35600000000048', application_mode: :groupement)
        other_grouping = create(:grouping, public_market:, mandataire_market_application: other_application)
        stranger = create(:grouping_member, :co_traitant, grouping: other_grouping, siret: '13002526500013')

        start_edition(stranger)

        expect(response).to have_http_status(:not_found)
        expect(stranger.reload.market_application).to be_nil
      end
    end

    context 'when the member is the mandataire' do
      it 'refuses the edition' do
        start_edition(grouping.mandataire_grouping_member)

        expect(response).to have_http_status(:not_found)
      end
    end

    context 'when a co_traitant tries to start the edition' do
      it 'refuses the edition' do
        application = create(:market_application, public_market:, siret: '80245139600021', application_mode: :groupement)
        co_traitant.update!(market_application: application)
        other = create(:grouping_member, :co_traitant, grouping:, siret: '13002526500013')
        sign_in_as_candidate(create(:user), application)

        post grouping_member_edition_candidate_market_application_path(application.identifier, other)

        expect(other.reload.market_application).to be_nil
      end
    end
  end
end
