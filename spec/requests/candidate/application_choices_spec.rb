# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Candidate::ApplicationChoices', type: :request do
  let(:editor) { create(:editor) }
  let(:public_market) { create(:public_market, :completed, editor:) }
  let(:siret) { '73282932000074' }
  let(:user) { create(:user) }
  let!(:solo_application) do
    create(:market_application, :completed, public_market:, siret:, user:, application_mode: :solo)
  end

  before do
    allow(SiretValidator).to receive(:valid?).and_return(true)
    allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(true)
  end

  def choice_path(market_application = solo_application)
    application_choice_candidate_market_application_path(market_application.identifier)
  end

  describe 'GET .../aiguillage' do
    context 'when signed in' do
      before { sign_in_as_candidate(user, solo_application) }

      it 'lists the applications of the company on the consultation' do
        get choice_path

        expect(response).to have_http_status(:ok)
        expect(response.body).to include(I18n.t('candidate.application_choices.show.title'))
        expect(response.body).to include(ERB::Util.html_escape(public_market.name))
      end

      it 'offers to start a grouping when only the individual application exists' do
        get choice_path

        expect(response.body).to include(I18n.t('candidate.application_choices.show.groupement.button'))
        expect(response.body).not_to include(I18n.t('candidate.application_choices.show.solo.button'))
      end

      it 'offers to apply alone when only the grouping exists' do
        groupement_application = create(:market_application, public_market:, siret:, user:, application_mode: :groupement)
        create(:grouping, public_market:, mandataire_market_application: groupement_application)
        solo_application.destroy!
        sign_in_as_candidate(user, groupement_application)

        get choice_path(groupement_application)

        expect(response.body).to include(I18n.t('candidate.application_choices.show.solo.button'))
        expect(response.body).not_to include(I18n.t('candidate.application_choices.show.groupement.button'))
      end

      it 'offers nothing new once both applications exist' do
        groupement_application = create(:market_application, public_market:, siret:, user:, application_mode: :groupement)
        create(:grouping, public_market:, mandataire_market_application: groupement_application)

        get choice_path

        expect(response.body).not_to include(I18n.t('candidate.application_choices.show.new_application'))
      end

      it 'offers nothing new after the deadline' do
        public_market.update_column(:deadline, 1.day.ago)

        get choice_path

        expect(response).to have_http_status(:ok)
        expect(response.body).not_to include(I18n.t('candidate.application_choices.show.new_application'))
      end

      it 'does not list the applications of other consultations' do
        other_market = create(:public_market, :completed, editor:, name: 'Consultation voisine')
        other_market_application = create(:market_application, public_market: other_market, siret:, user:,
          application_mode: :solo)

        get choice_path

        expect(response.body).to include(solo_application.identifier)
        expect(response.body).not_to include(other_market_application.identifier)
      end

      it 'does not list the applications the candidate made for another company' do
        other_company_application = create(:market_application, public_market:, siret: '80245139601003', user:,
          application_mode: :groupement)

        get choice_path

        expect(response.body).to include(solo_application.identifier)
        expect(response.body).not_to include(other_company_application.identifier)
      end

      it 'does not list the applications of another candidate of the company' do
        other_user_application = create(:market_application, public_market:, siret:, user: create(:user),
          application_mode: :groupement)

        get choice_path

        expect(response.body).not_to include(other_user_application.identifier)
      end

      it 'sends an application whose mode is not chosen yet to the mode choice' do
        undecided = create(:market_application, public_market:, siret: '80245139601003', user:)
        sign_in_as_candidate(user, undecided)

        get choice_path(undecided)

        expect(response).to redirect_to(application_mode_candidate_market_application_path(undecided.identifier))
      end

      it 'returns 404 when the feature flag is disabled' do
        allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(false)

        get choice_path

        expect(response).to have_http_status(:not_found)
      end
    end

    it 'asks to sign in when not authenticated' do
      get choice_path

      expect(response.body).to include(I18n.t('candidate.sessions.new.title'))
      expect(response.body).not_to include(I18n.t('candidate.application_choices.show.title'))
    end

    it 'refuses the application of another company' do
      other_application = create(:market_application, public_market:, siret: '80245139601003', user: create(:user),
        application_mode: :solo)
      sign_in_as_candidate(user, solo_application)

      get choice_path(other_application)

      expect(response.body).to include(I18n.t('candidate.sessions.new.title'))
      expect(response.body).not_to include(I18n.t('candidate.application_choices.show.title'))
    end
  end

  describe 'POST .../aiguillage' do
    context 'when signed in' do
      before { sign_in_as_candidate(user, solo_application) }

      it 'starts the grouping and sends the candidate to its first step' do
        expect { post choice_path, params: { application_mode: 'groupement' } }.to change(MarketApplication, :count).by(1)

        groupement_application = MarketApplication.order(:created_at).last
        expect(groupement_application).to be_mandataire_of_grouping
        expect(groupement_application.user).to eq(user)
        expect(response).to redirect_to(grouping_legal_type_candidate_market_application_path(groupement_application.identifier))
      end

      it 'leaves the individual application transmitted' do
        post choice_path, params: { application_mode: 'groupement' }

        expect(solo_application.reload).to be_completed
      end

      it 'refuses a second individual application' do
        expect { post choice_path, params: { application_mode: 'solo' } }.not_to change(MarketApplication, :count)

        expect(response).to redirect_to(choice_path)
        expect(flash[:alert]).to eq(I18n.t('candidate.validations.already_solo'))
      end

      it 'refuses after the deadline' do
        public_market.update_column(:deadline, 1.day.ago)

        expect { post choice_path, params: { application_mode: 'groupement' } }.not_to change(MarketApplication, :count)
        expect(flash[:alert]).to eq(I18n.t('candidate.validations.deadline_passed_for_new_application'))
      end
    end

    it 'creates nothing when not authenticated' do
      expect { post choice_path, params: { application_mode: 'groupement' } }.not_to change(MarketApplication, :count)
    end
  end

  describe 'reopening the individual application from the aiguillage' do
    let(:token) { solo_application.generate_token_for(:individual_reopening) }

    before { sign_in_as_candidate(user, solo_application) }

    it 'offers to modify the individual application when the candidate comes from the editor' do
      get choice_path, params: { reprise: token }

      expect(response.body).to include(I18n.t('candidate.application_choices.show.reopen.button'))
    end

    it 'only offers to consult it otherwise' do
      get choice_path

      expect(response.body).not_to include(I18n.t('candidate.application_choices.show.reopen.button'))
    end

    it 'ignores a forged token' do
      get choice_path, params: { reprise: 'forged' }

      expect(response.body).not_to include(I18n.t('candidate.application_choices.show.reopen.button'))
    end

    it 'reopens the individual application and sends the candidate back to it' do
      post choice_path, params: { choice: 'reopen_individual', reprise: token }

      expect(solo_application.reload).not_to be_completed
      expect(response).to redirect_to(step_candidate_market_application_path(solo_application.identifier, :company_identification))
    end

    it 'keeps the token when the reopening is refused' do
      solo_application.update_columns(sync_status: MarketApplication.sync_statuses[:sync_processing])

      post choice_path, params: { choice: 'reopen_individual', reprise: token }

      expect(response).to redirect_to(
        application_choice_candidate_market_application_path(solo_application.identifier, reprise: token)
      )
    end

    it 'refuses to reopen without the token' do
      post choice_path, params: { choice: 'reopen_individual' }

      expect(solo_application.reload).to be_completed
      expect(response).to redirect_to(choice_path)
    end
  end

  describe 'after signing in from the aiguillage' do
    it 'comes back to the aiguillage' do
      get choice_path

      sign_in_as_candidate(user, solo_application)

      expect(response).to redirect_to(choice_path)
    end

    it 'ignores a stored page of another application' do
      other_application = create(:market_application, public_market:, siret:, user:, application_mode: :groupement)
      create(:grouping, public_market:, mandataire_market_application: other_application)
      get choice_path(other_application)

      sign_in_as_candidate(user, solo_application)

      expect(response).not_to redirect_to(choice_path(other_application))
    end

    it 'keeps the reopening token across the sign in' do
      token = solo_application.generate_token_for(:individual_reopening)
      get choice_path, params: { reprise: token }

      sign_in_as_candidate(user, solo_application)

      expect(response).to redirect_to(
        application_choice_candidate_market_application_path(solo_application.identifier, reprise: token)
      )
    end
  end
end
