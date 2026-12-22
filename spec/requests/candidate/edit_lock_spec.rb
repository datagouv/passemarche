# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'One person at a time on the form of a co_traitant', type: :request do
  let(:public_market) { create(:public_market, :completed) }
  let(:mandataire_user) { create(:user) }
  let(:co_traitant_user) { create(:user) }
  let(:mandataire_application) do
    create(:market_application, public_market:, siret: '73282932000074', application_mode: :groupement, user: mandataire_user)
  end
  let(:grouping) { create(:grouping, public_market:, mandataire_market_application: mandataire_application) }
  let(:co_traitant_application) do
    create(:market_application, public_market:, siret: '80245139600021', application_mode: :groupement, user: co_traitant_user)
  end
  let!(:co_traitant) do
    create(:grouping_member, :co_traitant, grouping:, siret: '80245139600021', market_application: co_traitant_application,
      status: :in_progress, invitation_token: 'token', invitation_token_created_at: Time.current)
  end
  let(:identifier) { co_traitant_application.identifier }

  before do
    allow(SiretValidator).to receive(:valid?).and_return(true)
    allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(true)
  end

  context 'when the mandataire opens the form while the co_traitant is editing it' do
    let(:current_session_headers) { { 'X-Edit-Lock-Token' => co_traitant_application.reload.edit_lock_token } }

    before do
      co_traitant_application.lock_edit!(co_traitant_user)
      sign_in_as_candidate(mandataire_user, mandataire_application)
    end

    it 'sends the mandataire back to their dashboard to tell them' do
      get step_candidate_market_application_path(identifier, :market_information)

      expect(response).to redirect_to(
        grouping_dashboard_candidate_market_application_path(mandataire_application.identifier, modification_en_cours: co_traitant.id)
      )
    end

    it 'saves none of the entries of the mandataire and tells them so' do
      market_attribute = create(:market_attribute, :text_input, category_key: 'contact', subcategory_key: 'contact',
        public_markets: [public_market])

      patch step_candidate_market_application_path(identifier, :contact), params: {
        market_application: { market_attribute_responses_attributes: {
          '0' => { market_attribute_id: market_attribute.id, type: 'TextInput', text: 'Saisie du mandataire' }
        } }
      }, headers: current_session_headers

      expect(co_traitant_application.market_attribute_responses).to be_empty
      expect(edit_lock_holder(co_traitant_application)).to eq(co_traitant_user)
      expect(flash[:alert]).to eq(I18n.t('candidate.edit_lock.unsaved'))
    end

    it 'answers the status polling of the form without redirecting it' do
      get step_candidate_market_application_path(identifier, :summary, format: :json)

      expect(response).to have_http_status(:locked)
    end

    it 'refuses to extend the lock from a page opened before someone else took the form over' do
      sign_in_as_candidate(co_traitant_user, co_traitant_application)
      get step_candidate_market_application_path(identifier, :market_information)
      stale_token = co_traitant_application.reload.edit_lock_token
      co_traitant_application.unlock_edit!(co_traitant_user)
      co_traitant_application.lock_edit!(mandataire_user)
      co_traitant_application.unlock_edit!(mandataire_user)

      patch edit_lock_candidate_market_application_path(identifier, format: :json), headers: { 'X-Edit-Lock-Token' => stale_token }

      expect(response).to have_http_status(:locked)
      expect(edit_lock_holder(co_traitant_application)).to be_nil
    end

    it 'refuses to delete a document from a page opened before someone else took the form over' do
      delete delete_attachment_candidate_market_application_path(identifier, 'any-signed-id'),
        headers: { 'X-Edit-Lock-Token' => 'previous-session' }

      expect(response).to have_http_status(:locked)
    end

    it 'refuses to extend a lock held by someone else' do
      patch edit_lock_candidate_market_application_path(identifier, format: :json), headers: current_session_headers

      expect(response).to have_http_status(:locked)
      expect(edit_lock_holder(co_traitant_application)).to eq(co_traitant_user)
    end

    it 'also guards the lot selection' do
      create(:lot, public_market:)

      get lot_selection_candidate_market_application_path(identifier)

      expect(response).to redirect_to(
        grouping_dashboard_candidate_market_application_path(mandataire_application.identifier, modification_en_cours: co_traitant.id)
      )
    end

    it 'refuses to delete a document and says why' do
      delete delete_attachment_candidate_market_application_path(identifier, 'any-signed-id'), headers: current_session_headers

      expect(response).to have_http_status(:locked)
      expect(response.parsed_body['message']).to eq(I18n.t('candidate.edit_lock.locked'))
    end

    it 'lets the mandataire in once the co_traitant stayed inactive for the whole edit session' do
      travel(MarketApplication::EDIT_SESSION_TIMEOUT + 1.second) do
        get step_candidate_market_application_path(identifier, :market_information)

        expect(response).to have_http_status(:ok)
        expect(edit_lock_holder(co_traitant_application)).to eq(mandataire_user)
      end
    end
  end

  context 'when the co_traitant opens their form while the mandataire is editing it' do
    before do
      co_traitant_application.lock_edit!(mandataire_user)
      sign_in_as_candidate(co_traitant_user, co_traitant_application)
    end

    it 'sends the co_traitant back to their own dashboard to tell them' do
      get step_candidate_market_application_path(identifier, :market_information)

      expect(response).to redirect_to(
        grouping_dashboard_candidate_market_application_path(identifier, modification_en_cours: co_traitant.id)
      )
    end
  end

  context 'when nobody else is editing the form' do
    before { sign_in_as_candidate(mandataire_user, mandataire_application) }

    it 'locks it for the person who opens it' do
      get step_candidate_market_application_path(identifier, :market_information)

      expect(response).to have_http_status(:ok)
      expect(edit_lock_holder(co_traitant_application)).to eq(mandataire_user)
    end

    it 'carries the edit session token in the form' do
      get step_candidate_market_application_path(identifier, :market_information)

      expect(response.body).to include(%(name="edit_lock_token" value="#{co_traitant_application.reload.edit_lock_token}"))
    end

    it 'carries the edit session token in the lot selection' do
      create(:lot, public_market:)

      get lot_selection_candidate_market_application_path(identifier)

      expect(response.body).to include(%(name="edit_lock_token" value="#{co_traitant_application.reload.edit_lock_token}"))
    end

    it 'carries the edit session token in the summary' do
      get step_candidate_market_application_path(identifier, :summary)

      expect(response.body).to include(%(name="edit_lock_token" value="#{co_traitant_application.reload.edit_lock_token}"))
    end

    it 'carries the edit session token in the recovery of the company data' do
      get step_candidate_market_application_path(identifier, :api_data_recovery_status)

      expect(response.body).to include(%(name="edit_lock_token" value="#{co_traitant_application.reload.edit_lock_token}"))
    end

    it 'refuses the entries of a page opened before someone else took the form over' do
      get step_candidate_market_application_path(identifier, :market_information)
      stale_token = co_traitant_application.reload.edit_lock_token
      co_traitant_application.unlock_edit!(mandataire_user)
      co_traitant_application.lock_edit!(co_traitant_user)
      co_traitant_application.unlock_edit!(co_traitant_user)

      patch step_candidate_market_application_path(identifier, :market_information), params: { edit_lock_token: stale_token }

      expect(flash[:alert]).to eq(I18n.t('candidate.edit_lock.unsaved'))
      expect(edit_lock_holder(co_traitant_application)).to be_nil
    end

    it 'accepts the entries of a page of the current edit session' do
      get step_candidate_market_application_path(identifier, :market_information)

      patch step_candidate_market_application_path(identifier, :market_information),
        params: { edit_lock_token: co_traitant_application.reload.edit_lock_token }

      expect(flash[:alert]).to be_nil
    end

    it 'never extends the lock on an automatic status polling' do
      get step_candidate_market_application_path(identifier, :market_information)
      locked_until = co_traitant_application.reload.edit_locked_until

      travel 10.minutes do
        get step_candidate_market_application_path(identifier, :summary, format: :json)

        expect(co_traitant_application.reload.edit_locked_until).to eq(locked_until)
      end
    end

    it 'lets the page extend the lock while the person keeps typing' do
      get step_candidate_market_application_path(identifier, :market_information)

      expect(response.body).to include('data-controller="edit-lock-heartbeat"',
        edit_lock_candidate_market_application_path(identifier))
    end

    it 'extends the lock of the person editing the form' do
      get step_candidate_market_application_path(identifier, :market_information)

      travel 20.minutes do
        patch edit_lock_candidate_market_application_path(identifier, format: :json),
          headers: { 'X-Edit-Lock-Token' => co_traitant_application.reload.edit_lock_token }

        expect(response).to have_http_status(:no_content)
        expect(co_traitant_application.reload.edit_locked_until)
          .to be_within(1.second).of(MarketApplication::EDIT_SESSION_TIMEOUT.from_now)
      end
    end

    it 'does not ask the dashboard to extend any lock' do
      get grouping_dashboard_candidate_market_application_path(mandataire_application.identifier)

      expect(response.body).not_to include('data-controller="edit-lock-heartbeat"')
    end
  end

  context 'when the person editing the form goes back to their dashboard' do
    before do
      sign_in_as_candidate(mandataire_user, mandataire_application)
      get step_candidate_market_application_path(identifier, :market_information)
    end

    it 'keeps the form locked, since the form may still be open in another tab' do
      get grouping_dashboard_candidate_market_application_path(mandataire_application.identifier)

      expect(edit_lock_holder(co_traitant_application)).to eq(mandataire_user)
    end
  end

  context 'when the dashboard is asked to tell about an edition in progress' do
    before { sign_in_as_candidate(mandataire_user, mandataire_application) }

    def visit_dashboard(member_id)
      get grouping_dashboard_candidate_market_application_path(mandataire_application.identifier, modification_en_cours: member_id)
    end

    it 'shows the modal while someone else edits the form of the co_traitant' do
      co_traitant_application.lock_edit!(co_traitant_user)

      visit_dashboard(co_traitant.id)

      expect(response.body).to include('Une modification est déjà en cours')
      expect(response.body).to include('<meta name="turbo-cache-control" content="no-cache">')
    end

    it 'shows nothing once the form is free again' do
      visit_dashboard(co_traitant.id)

      expect(response.body).not_to include('Une modification est déjà en cours')
    end

    it 'never tells a co_traitant about the form of another co_traitant' do
      other_application = create(:market_application, public_market:, siret: '13002526500013', application_mode: :groupement)
      other = create(:grouping_member, :co_traitant, grouping:, siret: '13002526500013', market_application: other_application)
      other_application.lock_edit!(mandataire_user)
      sign_in_as_candidate(co_traitant_user, co_traitant_application)

      get grouping_dashboard_candidate_market_application_path(identifier, modification_en_cours: other.id)

      expect(response.body).not_to include('Une modification est déjà en cours')
    end

    it 'shows nothing for a member of another grouping' do
      other_application = create(:market_application, public_market:, siret: '35600000000048', application_mode: :groupement)
      other_grouping = create(:grouping, public_market:, mandataire_market_application: other_application)
      stranger_application = create(:market_application, public_market:, siret: '13002526500013', application_mode: :groupement)
      stranger = create(:grouping_member, :co_traitant, grouping: other_grouping, siret: '13002526500013',
        market_application: stranger_application)
      stranger_application.lock_edit!(co_traitant_user)

      visit_dashboard(stranger.id)

      expect(response.body).not_to include('Une modification est déjà en cours')
    end
  end

  context 'when the session of the person has expired' do
    it 'answers the lock extension with an unauthorized status rather than the login page' do
      patch edit_lock_candidate_market_application_path(identifier, format: :json)

      expect(response).to have_http_status(:unauthorized)
    end
  end

  context 'when a page is displayed' do
    before { sign_in_as_candidate(mandataire_user, mandataire_application) }

    it 'never lets Turbo prefetch the links, which would take or free a lock on hover' do
      get grouping_dashboard_candidate_market_application_path(mandataire_application.identifier)

      expect(response.body).to include('<meta name="turbo-prefetch" content="false">')
    end
  end

  context 'when an entry comes without the token of the edit session' do
    before do
      sign_in_as_candidate(mandataire_user, mandataire_application)
      get step_candidate_market_application_path(identifier, :market_information)
    end

    it 'saves none of the entries of a form step and says so' do
      market_attribute = create(:market_attribute, :text_input, category_key: 'contact', subcategory_key: 'contact',
        public_markets: [public_market])

      patch step_candidate_market_application_path(identifier, :contact), params: {
        market_application: { market_attribute_responses_attributes: {
          '0' => { market_attribute_id: market_attribute.id, type: 'TextInput', text: 'Saisie sans jeton' }
        } }
      }

      expect(co_traitant_application.market_attribute_responses).to be_empty
      expect(flash[:alert]).to eq(I18n.t('candidate.edit_lock.unsaved'))
    end

    it 'saves none of the chosen lots and says so' do
      lot = create(:lot, public_market:)

      patch lot_selection_candidate_market_application_path(identifier), params: { market_application: { lot_ids: [lot.id] } }

      expect(co_traitant_application.reload.lots).to be_empty
      expect(flash[:alert]).to eq(I18n.t('candidate.edit_lock.unsaved'))
    end

    it 'does not confirm the company identification and says so' do
      expect { patch company_identification_candidate_market_application_path(identifier) }
        .not_to have_enqueued_job(FetchApiDataCoordinatorJob)

      expect(response).to redirect_to(
        grouping_dashboard_candidate_market_application_path(mandataire_application.identifier, modification_en_cours: co_traitant.id)
      )
      expect(flash[:alert]).to eq(I18n.t('candidate.edit_lock.unsaved'))
    end

    it 'refuses to extend the lock' do
      patch edit_lock_candidate_market_application_path(identifier, format: :json)

      expect(response).to have_http_status(:locked)
    end

    it 'refuses to delete a document' do
      delete delete_attachment_candidate_market_application_path(identifier, 'any-signed-id')

      expect(response).to have_http_status(:locked)
    end

    it 'still lets the person read the form' do
      get step_candidate_market_application_path(identifier, :market_information)

      expect(response).to have_http_status(:ok)
    end

    it 'treats a HEAD request as a read' do
      head step_candidate_market_application_path(identifier, :market_information)

      expect(response).to have_http_status(:ok)
      expect(flash[:alert]).to be_nil
    end

    it 'keeps the form locked for the person who opened it' do
      patch edit_lock_candidate_market_application_path(identifier, format: :json)

      expect(edit_lock_holder(co_traitant_application)).to eq(mandataire_user)
    end
  end

  context 'when the mandataire works on their own application' do
    before { sign_in_as_candidate(mandataire_user, mandataire_application) }

    it 'accepts the entries without any edit session token' do
      patch step_candidate_market_application_path(mandataire_application.identifier, :market_information)

      expect(flash[:alert]).to be_nil
    end

    it 'never locks it' do
      get step_candidate_market_application_path(mandataire_application.identifier, :market_information)

      expect(edit_lock_holder(mandataire_application)).to be_nil
    end
  end
end
