# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Api::V1::MarketApplications', type: :request do
  let(:editor) { create(:editor, :authorized_and_active) }
  let(:public_market) { create(:public_market, :published, editor:) }
  let(:access_token) { oauth_access_token_for(editor) }

  before { allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(false) }

  describe 'POST /api/v1/public_markets/:public_market_id/market_applications' do
    let(:valid_siret) { '73282932000074' }
    let(:invalid_siret) { '12345678901234' }

    let(:valid_params) do
      {
        market_application: {
          siret: valid_siret
        }
      }
    end

    it 'creates market application successfully' do
      allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(false)

      post "/api/v1/public_markets/#{public_market.identifier}/market_applications",
        params: valid_params,
        headers: { 'Authorization' => "Bearer #{access_token}" },
        as: :json

      expect(response).to have_http_status(:created)
      json_response = response.parsed_body
      expect(json_response['identifier']).to match(/^VR-\d{4}-[A-Z0-9]{12}$/)
      expect(json_response['application_url']).to include('/candidate/market_applications/')
      expect(json_response['application_url']).to include('/company_identification')
    end

    it 'creates market application in database' do
      expect do
        post "/api/v1/public_markets/#{public_market.identifier}/market_applications",
          params: valid_params,
          headers: { 'Authorization' => "Bearer #{access_token}" },
          as: :json
      end.to change(MarketApplication, :count).by(1)

      application = MarketApplication.last
      expect(application.public_market).to eq(public_market)
      expect(application.siret).to eq(valid_siret)
    end

    it 'creates market application with provider_user_id' do
      params_with_provider = {
        market_application: {
          siret: valid_siret,
          provider_user_id: 'candidate-user-7'
        }
      }

      post "/api/v1/public_markets/#{public_market.identifier}/market_applications",
        params: params_with_provider,
        headers: { 'Authorization' => "Bearer #{access_token}" },
        as: :json

      expect(response).to have_http_status(:created)
      application = MarketApplication.last
      expect(application.provider_user_id).to eq('candidate-user-7')
    end

    it 'returns validation error when provider_user_id exceeds 255 characters' do
      long_provider_params = {
        market_application: {
          siret: valid_siret,
          provider_user_id: 'a' * 256
        }
      }

      post "/api/v1/public_markets/#{public_market.identifier}/market_applications",
        params: long_provider_params,
        headers: { 'Authorization' => "Bearer #{access_token}" },
        as: :json

      expect(response).to have_http_status(:unprocessable_content)
      json_response = response.parsed_body
      expect(json_response['errors']).to have_key('provider_user_id')
    end

    it 'points the application_url to the application mode choice screen when the groupement feature flag is enabled' do
      allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(true)

      post "/api/v1/public_markets/#{public_market.identifier}/market_applications",
        params: valid_params,
        headers: { 'Authorization' => "Bearer #{access_token}" },
        as: :json

      expect(response).to have_http_status(:created)
      json_response = response.parsed_body
      expect(json_response['application_url']).to include('/application_mode')
      expect(json_response['application_url']).not_to include('/company_identification')
    end

    it 'points to the aiguillage when the existing individual application already has a mode' do
      allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(true)
      solo_application = create(:market_application, public_market:, siret: valid_siret, application_mode: :solo)

      post "/api/v1/public_markets/#{public_market.identifier}/market_applications",
        params: valid_params,
        headers: { 'Authorization' => "Bearer #{access_token}" },
        as: :json

      expect(response).to have_http_status(:ok)
      json_response = response.parsed_body
      expect(json_response['application_url']).to end_with("/#{solo_application.identifier}/aiguillage")
    end

    it 'keeps the editor who sends the mode and the lots out of the aiguillage' do
      allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(true)
      lot = create(:lot, public_market:)
      solo_application = create(:market_application, public_market:, siret: valid_siret, application_mode: :solo)

      post "/api/v1/public_markets/#{public_market.identifier}/market_applications",
        params: { market_application: { siret: valid_siret, application_mode: 'solo', lot_ids: [lot.id] } },
        headers: { 'Authorization' => "Bearer #{access_token}" },
        as: :json

      expect(response.parsed_body['identifier']).to eq(solo_application.identifier)
      expect(response.parsed_body['application_url']).not_to include('/aiguillage')
    end

    it 'points to the aiguillage with a reopening token, leaving the transmitted individual application untouched' do
      allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(true)
      solo_application = create(:market_application, :completed, public_market:, siret: valid_siret, application_mode: :solo)
      groupement_application = create(:market_application, public_market:, siret: valid_siret, application_mode: :groupement)
      create(:grouping, public_market:, mandataire_market_application: groupement_application)

      post "/api/v1/public_markets/#{public_market.identifier}/market_applications",
        params: valid_params,
        headers: { 'Authorization' => "Bearer #{access_token}" },
        as: :json

      expect(solo_application.reload).to be_completed
      application_url = URI.parse(response.parsed_body['application_url'])
      expect(application_url.path).to end_with("/#{solo_application.identifier}/aiguillage")
      token = Rack::Utils.parse_query(application_url.query)['reprise']
      expect(MarketApplication.find_by_token_for(:individual_reopening, token)).to eq(solo_application)
    end

    it 'points to the grouping dashboard when a grouping started after an individual application in progress is confirmed' do
      allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(true)
      solo_application = create(:market_application, public_market:, siret: valid_siret, application_mode: :solo)
      groupement_application = create(:market_application, public_market:, siret: valid_siret, application_mode: :groupement)
      grouping = create(:grouping, public_market:, mandataire_market_application: groupement_application, legal_type: :solidaire)
      create(:grouping_member, :co_traitant, grouping:, siret: '80245139600021', invitation_token: 'token',
        invitation_token_created_at: Time.current)

      post "/api/v1/public_markets/#{public_market.identifier}/market_applications",
        params: valid_params,
        headers: { 'Authorization' => "Bearer #{access_token}" },
        as: :json

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body['identifier']).to eq(solo_application.identifier)
      expect(response.parsed_body['application_url']).to end_with("/#{groupement_application.identifier}/suivi")
    end

    it 'points to the grouping steps when a grouping started after an individual application in progress is not confirmed' do
      allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(true)
      solo_application = create(:market_application, public_market:, siret: valid_siret, application_mode: :solo)
      groupement_application = create(:market_application, public_market:, siret: valid_siret, application_mode: :groupement)
      create(:grouping, public_market:, mandataire_market_application: groupement_application, legal_type: nil)

      post "/api/v1/public_markets/#{public_market.identifier}/market_applications",
        params: valid_params,
        headers: { 'Authorization' => "Bearer #{access_token}" },
        as: :json

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body['identifier']).to eq(solo_application.identifier)
      expect(response.parsed_body['application_url']).to end_with("/#{groupement_application.identifier}/grouping_legal_type")
    end

    it 'keeps pointing to the grouping dashboard after the deadline when an individual application is in progress' do
      allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(true)
      create(:market_application, public_market:, siret: valid_siret, application_mode: :solo)
      groupement_application = create(:market_application, public_market:, siret: valid_siret, application_mode: :groupement)
      grouping = create(:grouping, public_market:, mandataire_market_application: groupement_application, legal_type: :solidaire)
      create(:grouping_member, :co_traitant, grouping:, siret: '80245139600021', invitation_token: 'token',
        invitation_token_created_at: Time.current)
      public_market.update_column(:deadline, 1.day.ago)

      post "/api/v1/public_markets/#{public_market.identifier}/market_applications",
        params: valid_params,
        headers: { 'Authorization' => "Bearer #{access_token}" },
        as: :json

      expect(response.parsed_body['application_url']).to end_with("/#{groupement_application.identifier}/suivi")
    end

    it 'points to the aiguillage of the grouping when the company is only mandataire' do
      allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(true)
      groupement_application = create(:market_application, public_market:, siret: valid_siret, application_mode: :groupement)
      grouping = create(:grouping, public_market:, mandataire_market_application: groupement_application, legal_type: :solidaire)
      create(:grouping_member, :co_traitant, grouping:, siret: '80245139600021', invitation_token: 'token',
        invitation_token_created_at: Time.current)

      expect do
        post "/api/v1/public_markets/#{public_market.identifier}/market_applications",
          params: valid_params,
          headers: { 'Authorization' => "Bearer #{access_token}" },
          as: :json
      end.not_to change(MarketApplication, :count)

      expect(response.parsed_body['application_url']).to end_with("/#{groupement_application.identifier}/aiguillage")
    end

    it 'keeps pointing to the application itself after the deadline' do
      allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(true)
      create(:market_application, public_market:, siret: valid_siret, application_mode: :solo)
      public_market.update_column(:deadline, 1.day.ago)

      post "/api/v1/public_markets/#{public_market.identifier}/market_applications",
        params: valid_params,
        headers: { 'Authorization' => "Bearer #{access_token}" },
        as: :json

      expect(response.parsed_body['application_url']).to include('/company_identification')
    end

    it 'points a grouping whose composition is not confirmed yet to the composition step' do
      allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(true)
      lot = create(:lot, public_market:)
      groupement_application = create(:market_application, public_market:, siret: valid_siret, application_mode: :groupement,
        lots: [lot])
      create(:grouping, public_market:, mandataire_market_application: groupement_application, legal_type: :solidaire)

      post "/api/v1/public_markets/#{public_market.identifier}/market_applications",
        params: { market_application: { siret: valid_siret, application_mode: 'groupement', lot_ids: [lot.id] } },
        headers: { 'Authorization' => "Bearer #{access_token}" },
        as: :json

      expect(response.parsed_body['application_url'])
        .to end_with("/#{groupement_application.identifier}/grouping_composition")
    end

    it 'keeps the attribute-keyed error format when the grouping cannot be created' do
      allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(true)
      lot = create(:lot, public_market:)
      create(:market_application, :completed, public_market:, siret: valid_siret, application_mode: :solo)

      post "/api/v1/public_markets/#{public_market.identifier}/market_applications",
        params: { market_application: { siret: valid_siret, application_mode: 'groupement', lot_ids: [lot.id],
                                        provider_user_id: 'x' * 256 } },
        headers: { 'Authorization' => "Bearer #{access_token}" },
        as: :json

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.parsed_body['errors']).to include('provider_user_id')
    end

    it 'points the grouping requested by the editor to its own steps' do
      allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(true)
      lot = create(:lot, public_market:)
      create(:market_application, :completed, public_market:, siret: valid_siret, application_mode: :solo)

      post "/api/v1/public_markets/#{public_market.identifier}/market_applications",
        params: { market_application: { siret: valid_siret, application_mode: 'groupement', lot_ids: [lot.id] } },
        headers: { 'Authorization' => "Bearer #{access_token}" },
        as: :json

      expect(response).to have_http_status(:created)
      groupement_application = MarketApplication.find_by!(identifier: response.parsed_body['identifier'])
      expect(groupement_application).to be_mandataire_of_grouping
      expect(response.parsed_body['application_url']).to end_with("/#{groupement_application.identifier}/lot_selection_mode")
    end

    it 'points to the groupement counterpart grouping_legal_type step when the existing application is mixte' do
      allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(true)
      solo_application = create(:market_application, public_market:, siret: valid_siret, application_mode: :solo)
      groupement_application = create(:market_application, public_market:, siret: valid_siret, application_mode: :groupement)
      create(:grouping, public_market:, mandataire_market_application: groupement_application, legal_type: nil, mixte: true)

      post "/api/v1/public_markets/#{public_market.identifier}/market_applications",
        params: valid_params,
        headers: { 'Authorization' => "Bearer #{access_token}" },
        as: :json

      expect(response).to have_http_status(:ok)
      json_response = response.parsed_body
      expect(json_response['identifier']).to eq(solo_application.identifier)
      expect(json_response['application_url']).to include("/#{groupement_application.identifier}/grouping_legal_type")
    end

    it 'points to the grouping dashboard when the mandataire composition is confirmed' do
      allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(true)
      solo_application = create(:market_application, public_market:, siret: valid_siret, application_mode: :solo)
      groupement_application = create(:market_application, public_market:, siret: valid_siret, application_mode: :groupement)
      grouping = create(:grouping, public_market:, mandataire_market_application: groupement_application, legal_type: :solidaire,
        mixte: true)
      create(:grouping_member, :co_traitant, grouping:, siret: '80245139600021', invitation_token: 'token',
        invitation_token_created_at: Time.current)

      post "/api/v1/public_markets/#{public_market.identifier}/market_applications",
        params: valid_params,
        headers: { 'Authorization' => "Bearer #{access_token}" },
        as: :json

      expect(response).to have_http_status(:ok)
      json_response = response.parsed_body
      expect(json_response['identifier']).to eq(solo_application.identifier)
      expect(json_response['application_url']).to include("/#{groupement_application.identifier}/suivi")
    end

    it 'returns error when public market not found' do
      post '/api/v1/public_markets/NONEXISTENT/market_applications',
        params: valid_params,
        headers: { 'Authorization' => "Bearer #{access_token}" },
        as: :json

      expect(response).to have_http_status(:not_found)
      json_response = response.parsed_body
      expect(json_response['error']).to eq('Public market not found')
    end

    it 'returns error when public market belongs to another editor' do
      other_editor = create(:editor)
      other_market = create(:public_market, :completed, editor: other_editor)

      post "/api/v1/public_markets/#{other_market.identifier}/market_applications",
        params: valid_params,
        headers: { 'Authorization' => "Bearer #{access_token}" },
        as: :json

      expect(response).to have_http_status(:not_found)
    end

    it 'returns validation errors for invalid SIRET' do
      invalid_params = {
        market_application: {
          siret: invalid_siret
        }
      }

      post "/api/v1/public_markets/#{public_market.identifier}/market_applications",
        params: invalid_params,
        headers: { 'Authorization' => "Bearer #{access_token}" },
        as: :json

      expect(response).to have_http_status(:unprocessable_content)
      json_response = response.parsed_body
      expect(json_response['errors']['siret']).to include('Le numéro de SIRET saisi est invalide ou non reconnu, veuillez vérifier votre saisie.')
    end

    it 'accepts La Poste SIRET (special case)' do
      la_poste_params = {
        market_application: {
          siret: '35600000000048'
        }
      }

      post "/api/v1/public_markets/#{public_market.identifier}/market_applications",
        params: la_poste_params,
        headers: { 'Authorization' => "Bearer #{access_token}" },
        as: :json

      expect(response).to have_http_status(:created)
      json_response = response.parsed_body
      expect(json_response['identifier']).to match(/^VR-\d{4}-[A-Z0-9]{12}$/)
    end

    it 'requires authentication' do
      post "/api/v1/public_markets/#{public_market.identifier}/market_applications",
        params: valid_params,
        as: :json

      expect(response).to have_http_status(:unauthorized)
    end

    context 'when the platform transmits the chosen lots' do
      let(:public_market) { create(:public_market, :published, :multi_type, editor:) }
      let(:lot) { public_market.lots.find_by!(name: 'Gros œuvre') }

      def post_application(lot_ids, application_mode: 'solo')
        post "/api/v1/public_markets/#{public_market.identifier}/market_applications",
          params: { market_application: { siret: valid_siret, application_mode:, lot_ids: } },
          headers: { 'Authorization' => "Bearer #{access_token}" },
          as: :json
      end

      it 'creates the application with the transmitted lots locked' do
        post_application([lot.id])

        expect(response).to have_http_status(:created)
        application = MarketApplication.find_by!(identifier: response.parsed_body['identifier'])
        expect(application.lots).to contain_exactly(lot)
        expect(application).to be_lots_locked
      end

      it 'rejects a lot that does not belong to the market' do
        foreign_lot = create(:lot)

        expect { post_application([lot.id, foreign_lot.id]) }.not_to change(MarketApplication, :count)
        expect(response).to have_http_status(:unprocessable_content)
        expect(response.parsed_body.dig('errors', 'lot_ids')).to include(
          I18n.t('activemodel.errors.models.lot_selection_policy.attributes.base.lot_outside_market')
        )
      end

      it 'rejects lots transmitted without the application mode' do
        post "/api/v1/public_markets/#{public_market.identifier}/market_applications",
          params: { market_application: { siret: valid_siret, lot_ids: [lot.id] } },
          headers: { 'Authorization' => "Bearer #{access_token}" },
          as: :json

        expect(response).to have_http_status(:unprocessable_content)
        expect(response.parsed_body.dig('errors', 'application_mode')).to be_present
      end

      it 'ignores the lots of a grouping application' do
        post_application([lot.id], application_mode: 'groupement')

        expect(response).to have_http_status(:created)
        application = MarketApplication.find_by!(identifier: response.parsed_body['identifier'])
        expect(application.lots).to be_empty
        expect(application.application_mode).to be_nil
      end

      it 'declares a lot transmitted twice only once' do
        post_application([lot.id, lot.id])

        expect(response).to have_http_status(:created)
        application = MarketApplication.find_by!(identifier: response.parsed_body['identifier'])
        expect(application.lots).to contain_exactly(lot)
      end

      it 'rejects a value that is not a lot identifier' do
        expect { post_application(['abc', lot.id]) }.not_to change(MarketApplication, :count)
        expect(response).to have_http_status(:unprocessable_content)
        expect(response.parsed_body.dig('errors', 'lot_ids')).to include(
          I18n.t('activemodel.errors.models.lot_selection_policy.attributes.base.invalid_lot_id')
        )
      end

      it 'rejects a boolean mixed with a valid lot instead of failing' do
        expect { post_application([lot.id, true]) }.not_to change(MarketApplication, :count)
        expect(response).to have_http_status(:unprocessable_content)
        expect(response.parsed_body.dig('errors', 'lot_ids')).to include(
          I18n.t('activemodel.errors.models.lot_selection_policy.attributes.base.invalid_lot_id')
        )
      end

      it 'rejects lot_ids that are not a list' do
        expect { post_application(lot.id) }.not_to change(MarketApplication, :count)
        expect(response).to have_http_status(:unprocessable_content)
        expect(response.parsed_body.dig('errors', 'lot_ids')).to be_present
      end
    end

    context 'when public market is not published' do
      let(:public_market) { create(:public_market, :completed, editor:) }

      it 'rejects the application creation' do
        post "/api/v1/public_markets/#{public_market.identifier}/market_applications",
          params: valid_params,
          headers: { 'Authorization' => "Bearer #{access_token}" },
          as: :json

        expect(response).to have_http_status(:unprocessable_content)
        json_response = response.parsed_body
        expect(json_response['error']).to eq(I18n.t('api.errors.market_not_published'))
      end

      it 'does not create a market application in database' do
        expect do
          post "/api/v1/public_markets/#{public_market.identifier}/market_applications",
            params: valid_params,
            headers: { 'Authorization' => "Bearer #{access_token}" },
            as: :json
        end.not_to change(MarketApplication, :count)
      end
    end
  end

  describe 'GET /api/v1/market_applications/:id/documents_package' do
    let(:market_application) { create(:market_application, public_market:, siret: '73282932000074') }

    before do
      allow_any_instance_of(WickedPdf).to receive(:pdf_from_string).and_return('fake pdf content')
      allow(PdfWatermarkService).to receive(:call) { |pdf_content| pdf_content }
      allow(Zip::OutputStream).to receive(:write_buffer).and_yield(double('zip_stream', put_next_entry: nil, write: nil)).and_return(double('zip_buffer', string: 'fake zip content'))
    end

    context 'when application is completed' do
      before do
        CompleteMarketApplication.call(market_application:)
        market_application.reload
      end

      it 'downloads documents package successfully' do
        get "/api/v1/market_applications/#{market_application.identifier}/documents_package",
          headers: { 'Authorization' => "Bearer #{access_token}" }

        expect(response).to have_http_status(:ok)
        expect(response.content_type).to eq('application/zip')
        expect(response.headers['Content-Disposition']).to include("documents_package_FT#{market_application.identifier}.zip")
        expect(response.body).to eq('fake zip content')
      end
    end

    context 'when application is not completed' do
      it 'returns error' do
        get "/api/v1/market_applications/#{market_application.identifier}/documents_package",
          headers: { 'Authorization' => "Bearer #{access_token}" }

        expect(response).to have_http_status(:unprocessable_content)
        json_response = response.parsed_body
        expect(json_response['error']).to eq('Application not completed')
      end
    end

    context 'when documents package is not available' do
      before do
        market_application.complete!
      end

      it 'returns error' do
        get "/api/v1/market_applications/#{market_application.identifier}/documents_package",
          headers: { 'Authorization' => "Bearer #{access_token}" }

        expect(response).to have_http_status(:not_found)
        json_response = response.parsed_body
        expect(json_response['error']).to eq('Documents package not available')
      end
    end

    context 'when market application belongs to another editor' do
      let(:other_editor) { create(:editor) }
      let(:other_market) { create(:public_market, :completed, editor: other_editor) }
      let(:other_application) { create(:market_application, public_market: other_market, siret: '73282932000074') }

      before do
        CompleteMarketApplication.call(market_application: other_application)
        other_application.reload
      end

      it 'returns error' do
        get "/api/v1/market_applications/#{other_application.identifier}/documents_package",
          headers: { 'Authorization' => "Bearer #{access_token}" }

        expect(response).to have_http_status(:not_found)
        json_response = response.parsed_body
        expect(json_response['error']).to eq('Market application not found')
      end
    end

    context 'when market application does not exist' do
      it 'returns error' do
        get '/api/v1/market_applications/NONEXISTENT/documents_package',
          headers: { 'Authorization' => "Bearer #{access_token}" }

        expect(response).to have_http_status(:not_found)
        json_response = response.parsed_body
        expect(json_response['error']).to eq('Market application not found')
      end
    end

    it 'requires authentication' do
      get "/api/v1/market_applications/#{market_application.identifier}/documents_package"

      expect(response).to have_http_status(:unauthorized)
    end
  end
end
