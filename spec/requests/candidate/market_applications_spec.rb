# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Candidate::MarketApplications', type: :request do
  include ActiveJob::TestHelper
  include ApiResponses::InseeResponses
  include ApiResponses::RneResponses
  include ApiResponses::DgfipResponses
  include ApiResponses::QualibatResponses
  include ApiResponses::ChiffresAffairesResponses

  let(:editor) { create(:editor) }
  let(:public_market) { create(:public_market, :completed, editor:) }
  let(:candidate_user) { create(:user) }
  let(:market_application) { create(:market_application, public_market:, siret: '73282932000074') }
  let(:completed_market_application) { create(:market_application, :completed, public_market:, siret: '73282932000074') }

  before do
    allow_any_instance_of(Candidate::ApplicationController).to receive(:current_candidate).and_return(candidate_user)
    allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(false)

    create(:market_attribute, key: 'company_name', category_key: 'identite_entreprise', subcategory_key: 'market_information', public_markets: [public_market])
    create(:market_attribute, key: 'exclusion_question', category_key: 'exclusion_criteria', subcategory_key: 'exclusion_criteria', public_markets: [public_market])
    create(:market_attribute, key: 'turnover', category_key: 'economic_capacities', subcategory_key: 'economic_capacities', public_markets: [public_market])
    create(:market_attribute, key: 'certificates', category_key: 'technical_capacities', subcategory_key: 'technical_capacities', public_markets: [public_market])
  end

  STEPS = %i[
    api_data_recovery_status
    market_information
    exclusion_criteria
    economic_capacities
    technical_capacities
    summary
  ].freeze

  before do
    # Mock API credentials to prevent leaking real tokens in CI logs
    allow(Rails.application.credentials).to receive(:api_entreprise).and_return(
      OpenStruct.new(
        base_url: 'https://entreprise.api.gouv.fr/',
        token: 'test_token_123'
      )
    )

    allow_any_instance_of(WickedPdf).to receive(:pdf_from_string).and_return('fake pdf content')
    allow(PdfWatermarkService).to receive(:call) { |pdf_content| pdf_content }

    # Stub ActiveStorage download to prevent file system access in tests
    allow_any_instance_of(ActiveStorage::Blob).to receive(:download).and_return('fake pdf content')

    allow(Zip::OutputStream).to receive(:write_buffer).and_yield(double('zip_stream', put_next_entry: nil, write: nil)).and_return(double('zip_buffer', string: 'fake zip content'))

    # Stub INSEE API calls for general tests (default SIRET)
    stub_request(:get, %r{https://.*entreprise\.api\.gouv\.fr/v3/insee/sirene/etablissements/})
      .with(
        query: hash_including(
          'context' => 'Candidature marché public',
          'recipient' => '13002526500013'
        )
      )
      .to_return(
        status: 200,
        body: insee_etablissement_success_response(siret: '73282932000074'),
        headers: { 'Content-Type' => 'application/json' }
      )

    # Stub RNE API calls for general tests
    stub_request(:get, %r{https://.*entreprise\.api\.gouv\.fr/v3/inpi/rne/unites_legales/\d+/extrait_rne})
      .with(
        query: hash_including(
          'context' => 'Candidature marché public',
          'recipient' => '13002526500013'
        )
      )
      .to_return(
        status: 200,
        body: '{"data": {"identite_entreprise": {"adresse_siege_social": {}}}, "dirigeants_et_associes": []}',
        headers: { 'Content-Type' => 'application/json' }
      )

    # Stub GenerateDocumentsPackage to avoid ActiveStorage download issues in tests
    allow_any_instance_of(GenerateDocumentsPackage).to receive(:call) do |instance|
      # Attach a fake documents package
      instance.context.market_application.documents_package.attach(
        io: StringIO.new('fake zip content'),
        filename: "documents_package_FT#{instance.context.market_application.identifier}.zip",
        content_type: 'application/zip'
      )
      instance.context.documents_package = instance.context.market_application.documents_package
      instance.context
    end
  end

  describe 'GET /candidate/market_applications/:identifier/:step' do
    context 'when the groupement feature flag is enabled and no mode has been chosen yet' do
      before { allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(true) }

      it 'redirects to the application mode choice screen instead of rendering the step' do
        get "/candidate/market_applications/#{market_application.identifier}/summary"

        expect(response).to redirect_to(
          application_mode_candidate_market_application_path(market_application.identifier)
        )
      end
    end

    context 'when the step is unknown' do
      it 'responds with not found' do
        get "/candidate/market_applications/#{market_application.identifier}/true"

        expect(response).to have_http_status(:not_found)
      end
    end

    STEPS.each_with_index do |step, idx|
      context 'when application is not completed' do
        it "redirects correctly after #{step} step" do
          patch "/candidate/market_applications/#{market_application.identifier}/#{step}"
          expect_correct_redirect_for_step(step, idx, market_application.identifier)
        end
      end

      context 'when application is completed' do
        it "redirects to sync status from #{step} step when performing get requests" do
          get "/candidate/market_applications/#{completed_market_application.identifier}/#{step}"
          expect(response).to redirect_to(candidate_sync_status_path(completed_market_application.identifier))
        end

        it "redirects to sync status from #{step} step when performing patch requests" do
          patch "/candidate/market_applications/#{completed_market_application.identifier}/#{step}"
          expect(response).to redirect_to(candidate_sync_status_path(completed_market_application.identifier))
        end
      end
    end

    it 'returns 404 for non-existent market application' do
      get '/candidate/market_applications/NONEXISTENT/company_identification'

      expect(response).to have_http_status(:not_found)
      expect(response.body).to include('<h1 class="fr-h3">La candidature recherchée n&#39;a pas été trouvée</h1>')
    end

    it 'displays company_identification step' do
      get "/candidate/market_applications/#{market_application.identifier}/company_identification"

      expect(response).to have_http_status(:success)
      expect(response.body).to include('Bienvenue,')
      expect(response.body).to include(market_application.siret)
    end

    context 'when the step has a blank email_input response' do
      let!(:email_attribute) do
        create(:market_attribute, :email,
          key: 'identite_entreprise_contact_email',
          category_key: 'identite_entreprise',
          subcategory_key: 'identite_entreprise_contact',
          public_markets: [public_market])
      end
      let!(:email_response) do
        create(:market_attribute_response_email_input,
          market_application:,
          market_attribute: email_attribute,
          value: nil)
      end

      it 'pre-fills the email field with the authenticated user email' do
        get "/candidate/market_applications/#{market_application.identifier}/identite_entreprise_contact"

        expect(response).to have_http_status(:success)
        expect(response.body).to include(candidate_user.email)
      end
    end

    context 'when the step has an email_input response already filled' do
      let(:existing_email) { 'already@filled.com' }
      let!(:email_attribute) do
        create(:market_attribute, :email,
          key: 'identite_entreprise_contact_email',
          category_key: 'identite_entreprise',
          subcategory_key: 'identite_entreprise_contact',
          public_markets: [public_market])
      end
      let!(:email_response) do
        create(:market_attribute_response_email_input,
          market_application:,
          market_attribute: email_attribute,
          value: { text: existing_email })
      end

      it 'does not override the existing value' do
        get "/candidate/market_applications/#{market_application.identifier}/identite_entreprise_contact"

        expect(response).to have_http_status(:success)
        expect(response.body).to include(existing_email)
        expect(response.body).not_to include(candidate_user.email)
      end
    end
  end

  describe 'GET /candidate/market_applications/:identifier/api_data_recovery_status' do
    it 'enqueues FetchApiDataCoordinatorJob when api_fetch_status is empty' do
      public_market.market_attributes << create(:market_attribute, api_name: 'insee', api_key: 'siret')
      market_application.update!(api_fetch_status: {})

      expect do
        get "/candidate/market_applications/#{market_application.identifier}/api_data_recovery_status"
      end.to have_enqueued_job(FetchApiDataCoordinatorJob).with(market_application.id, %w[insee])
    end

    it 'does not enqueue FetchApiDataCoordinatorJob when api_fetch_status is already present' do
      market_application.update!(api_fetch_status: { 'insee' => { 'status' => 'completed' } })

      expect do
        get "/candidate/market_applications/#{market_application.identifier}/api_data_recovery_status"
      end.not_to have_enqueued_job(FetchApiDataCoordinatorJob)
    end

    context 'when the application belongs to a co_traitant' do
      let(:mandataire_application) { create(:market_application, public_market:, application_mode: :groupement) }
      let(:grouping) do
        create(:grouping, public_market:, mandataire_market_application: mandataire_application, legal_type: :solidaire)
      end
      let(:market_application) do
        create(:market_application, public_market:, siret: '80245139601003', application_mode: :groupement)
      end

      before do
        allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(true)
        allow(SiretValidator).to receive(:valid?).and_return(true)
        create(:grouping_member, :co_traitant, grouping:, market_application:, siret: market_application.siret,
          invitation_token_created_at: Time.current)
      end

      it 'points the previous button to the grouping dashboard instead of the company identification page' do
        get "/candidate/market_applications/#{market_application.identifier}/api_data_recovery_status"

        expect(response.body).to include(
          %(href="#{grouping_dashboard_candidate_market_application_path(market_application.identifier)}")
        )
        expect(response.body).not_to include(company_identification_candidate_market_application_path(market_application.identifier))
      end

      it 'points the previous button to the grouping dashboard even when the market has lots' do
        mandataire_application.lots << create(:lot, public_market:)

        get "/candidate/market_applications/#{market_application.identifier}/api_data_recovery_status"

        expect(response.body).to include(
          %(href="#{grouping_dashboard_candidate_market_application_path(market_application.identifier)}")
        )
        expect(response.body).not_to include(lot_selection_candidate_market_application_path(market_application.identifier))
      end
    end

    context 'when the application is solo and the groupement feature flag is enabled' do
      before do
        allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(true)
        market_application.update!(application_mode: :solo)
      end

      it 'points the previous button to the read-only application mode choice instead of the welcome page' do
        get "/candidate/market_applications/#{market_application.identifier}/api_data_recovery_status"

        expect(response.body).to include(
          %(href="#{application_mode_candidate_market_application_path(market_application.identifier, readonly: true)}")
        )
        expect(response.body).not_to include(company_identification_candidate_market_application_path(market_application.identifier))
      end
    end

    context 'when the application is solo and the groupement feature flag is disabled' do
      it 'keeps the previous button on the welcome page' do
        market_application.update!(application_mode: :solo)

        get "/candidate/market_applications/#{market_application.identifier}/api_data_recovery_status"

        expect(response.body).to include(
          %(href="#{company_identification_candidate_market_application_path(market_application.identifier)}")
        )
      end
    end
  end

  describe 'PATCH /candidate/market_applications/:identifier/company_identification' do
    let(:next_step) { 'api_data_recovery_status' }

    context 'with locked SIRET' do
      it 'redirects to next step without changing SIRET' do
        original_siret = market_application.siret

        patch "/candidate/market_applications/#{market_application.identifier}/company_identification"

        expect(response).to redirect_to(
          "/candidate/market_applications/#{market_application.identifier}/#{next_step}"
        )

        market_application.reload
        expect(market_application.siret).to eq(original_siret)
      end

      it 'ignores SIRET parameter attempts' do
        original_siret = market_application.siret
        attempted_siret = '35600000000048'

        patch "/candidate/market_applications/#{market_application.identifier}/company_identification",
          params: { market_application: { siret: attempted_siret } }

        expect(response).to redirect_to(
          "/candidate/market_applications/#{market_application.identifier}/#{next_step}"
        )

        market_application.reload
        expect(market_application.siret).to eq(original_siret)
        expect(market_application.siret).not_to eq(attempted_siret)
      end
    end

    context 'with INSEE API integration' do
      let(:api_siret) { '41816609600069' }
      let(:api_market_application) { create(:market_application, public_market:, siret: api_siret) }
      let(:api_url) { "https://entreprise.api.gouv.fr/v3/insee/sirene/etablissements/#{api_siret}" }
      let(:token) { 'test_token_123' }
      let(:api_entreprise_credentials) do
        OpenStruct.new(
          base_url: 'https://entreprise.api.gouv.fr/',
          token:
        )
      end

      let!(:siret_attribute) do
        create(:market_attribute, :text_input, :from_api,
          key: 'identite_entreprise_identification_siret',
          api_name: 'insee',
          api_key: 'siret',
          public_markets: [public_market])
      end

      let!(:category_attribute) do
        create(:market_attribute, :text_input, :from_api,
          key: 'identite_entreprise_identification_categorie',
          api_name: 'insee',
          api_key: 'category',
          public_markets: [public_market])
      end

      let!(:qualibat_attribute) do
        create(:market_attribute, :inline_file_upload, :from_api,
          key: 'capacites_techniques_professionnelles_certificats_qualibat',
          api_name: 'qualibat',
          api_key: 'document',
          public_markets: [public_market])
      end

      let!(:chiffres_affaires_attribute) do
        create(:market_attribute, :capacite_economique_financiere_chiffre_affaires_global_annuel, :from_api,
          key: 'capacite_economique_financiere_chiffre_affaires_global_annuel',
          api_name: 'dgfip_chiffres_affaires',
          api_key: 'chiffres_affaires_data',
          public_markets: [public_market])
      end

      before do
        # Credentials are already mocked in the main before block, no need to re-mock

        stub_request(:get, api_url)
          .with(
            query: hash_including(
              'context' => 'Candidature marché public',
              'recipient' => '13002526500013'
            ),
            headers: { 'Authorization' => "Bearer #{token}" }
          )
          .to_return(
            status: 200,
            body: insee_etablissement_success_response(siret: api_siret),
            headers: { 'Content-Type' => 'application/json' }
          )

        # Stub RNE API call
        siren = api_siret[0..8]
        rne_api_url = "https://entreprise.api.gouv.fr/v3/inpi/rne/unites_legales/#{siren}/extrait_rne"
        stub_request(:get, rne_api_url)
          .with(
            query: hash_including(
              'context' => 'Candidature marché public',
              'recipient' => '13002526500013'
            ),
            headers: { 'Authorization' => "Bearer #{token}" }
          )
          .to_return(
            status: 200,
            body: rne_extrait_success_response(siren:),
            headers: { 'Content-Type' => 'application/json' }
          )

        # Stub Qualibat API call
        qualibat_api_url = "https://entreprise.api.gouv.fr/v4/qualibat/etablissements/#{api_siret}/certification_batiment"
        stub_request(:get, qualibat_api_url)
          .with(
            query: hash_including(
              'context' => 'Candidature marché public',
              'recipient' => '13002526500013'
            ),
            headers: { 'Authorization' => "Bearer #{token}" }
          )
          .to_return(
            status: 200,
            body: qualibat_success_response,
            headers: { 'Content-Type' => 'application/json' }
          )

        # Stub DGFIP API call
        dgfip_api_url = "https://entreprise.api.gouv.fr/v4/dgfip/unites_legales/#{siren}/attestation_fiscale"
        stub_request(:get, dgfip_api_url)
          .with(
            query: hash_including(
              'context' => 'Candidature marché public',
              'recipient' => '13002526500013'
            ),
            headers: { 'Authorization' => "Bearer #{token}" }
          )
          .to_return(
            status: 200,
            body: dgfip_attestation_fiscale_success_response(siren:),
            headers: { 'Content-Type' => 'application/json' }
          )

        # Stub DGFIP document download
        dgfip_document_url = "https://storage.entreprise.api.gouv.fr/siade/1569139162-#{siren}-attestation_fiscale_dgfip.pdf"
        stub_request(:get, dgfip_document_url)
          .to_return(
            status: 200,
            body: '%PDF-1.4 test document',
            headers: { 'Content-Type' => 'application/pdf' }
          )

        # Stub Qualibat document download
        qualibat_document_url = 'https://raw.githubusercontent.com/etalab/siade_staging_data/refs/heads/develop/payloads/api_entreprise_v4_qualibat_certifications_batiment/exemple-qualibat.pdf'
        stub_request(:get, qualibat_document_url)
          .to_return(
            status: 200,
            body: '%PDF-1.4 qualibat test document with enough bytes to pass minimum size validation requiring at least 100 bytes total',
            headers: { 'Content-Type' => 'application/pdf' }
          )

        # Stub DGFIP chiffres d'affaires API call
        dgfip_chiffres_affaires_url = "https://entreprise.api.gouv.fr/v3/dgfip/etablissements/#{api_siret}/chiffres_affaires"
        stub_request(:get, dgfip_chiffres_affaires_url)
          .with(
            query: hash_including(
              'context' => 'Candidature marché public',
              'recipient' => '13002526500013'
            ),
            headers: { 'Authorization' => "Bearer #{token}" }
          )
          .to_return(
            status: 200,
            body: chiffres_affaires_success_response,
            headers: { 'Content-Type' => 'application/json' }
          )
      end

      it 'calls INSEE API and redirects to status page' do
        perform_enqueued_jobs do
          patch "/candidate/market_applications/#{api_market_application.identifier}/company_identification"
        end

        expect(response).to redirect_to(
          "/candidate/market_applications/#{api_market_application.identifier}/api_data_recovery_status"
        )

        api_market_application.reload
        expect(api_market_application.siret).to eq(api_siret)
      end

      it 'populates market_attribute_responses with API data' do
        perform_enqueued_jobs do
          patch "/candidate/market_applications/#{api_market_application.identifier}/company_identification"
        end

        api_market_application.reload

        verify_api_responses_populated
        verify_api_fetch_statuses
        verify_navigation_through_status_page
      end

      context 'when INSEE API fails' do
        before do
          stub_request(:get, api_url)
            .with(
              query: hash_including(
                'context' => 'Candidature marché public',
                'recipient' => '13002526500013'
              ),
              headers: { 'Authorization' => "Bearer #{token}" }
            )
            .to_return(
              status: 404,
              body: insee_etablissement_not_found_response,
              headers: { 'Content-Type' => 'application/json' }
            )

          # Also stub RNE API call
          siren = api_siret[0..8]
          rne_api_url = "https://entreprise.api.gouv.fr/v3/inpi/rne/unites_legales/#{siren}/extrait_rne"
          stub_request(:get, rne_api_url)
            .with(
              query: hash_including(
                'context' => 'Candidature marché public',
                'recipient' => '13002526500013'
              ),
              headers: { 'Authorization' => "Bearer #{token}" }
            )
            .to_return(
              status: 404,
              body: rne_extrait_not_found_response,
              headers: { 'Content-Type' => 'application/json' }
            )

          qualibat_api_url = "https://entreprise.api.gouv.fr/v4/qualibat/etablissements/#{api_siret}/certification_batiment"
          stub_request(:get, qualibat_api_url)
            .with(
              query: hash_including(
                'context' => 'Candidature marché public',
                'recipient' => '13002526500013'
              ),
              headers: { 'Authorization' => "Bearer #{token}" }
            )
            .to_return(
              status: 404,
              body: qualibat_not_found_response,
              headers: { 'Content-Type' => 'application/json' }
            )

          # Also stub DGFIP API call to fail
          dgfip_api_url = "https://entreprise.api.gouv.fr/v4/dgfip/unites_legales/#{siren}/attestation_fiscale"
          stub_request(:get, dgfip_api_url)
            .with(
              query: hash_including(
                'context' => 'Candidature marché public',
                'recipient' => '13002526500013'
              ),
              headers: { 'Authorization' => "Bearer #{token}" }
            )
            .to_return(
              status: 404,
              body: dgfip_attestation_fiscale_not_found_response,
              headers: { 'Content-Type' => 'application/json' }
            )

          # Also stub DGFIP chiffres d'affaires API call to fail
          dgfip_chiffres_affaires_url = "https://entreprise.api.gouv.fr/v3/dgfip/etablissements/#{api_siret}/chiffres_affaires"
          stub_request(:get, dgfip_chiffres_affaires_url)
            .with(
              query: hash_including(
                'context' => 'Candidature marché public',
                'recipient' => '13002526500013'
              ),
              headers: { 'Authorization' => "Bearer #{token}" }
            )
            .to_return(
              status: 404,
              body: { errors: [{ code: '00404', title: 'Not found' }] }.to_json,
              headers: { 'Content-Type' => 'application/json' }
            )
        end

        it 'creates responses marked as manual_after_api_failure' do
          perform_enqueued_jobs do
            patch "/candidate/market_applications/#{api_market_application.identifier}/company_identification"
          end

          expect(response).to redirect_to(
            "/candidate/market_applications/#{api_market_application.identifier}/api_data_recovery_status"
          )

          api_market_application.reload
          expect(api_market_application.siret).to eq(api_siret)

          # Verify API failure was handled by jobs
          expect(api_market_application.market_attribute_responses.count).to eq(4)

          # Verify responses are marked as manual_after_api_failure
          responses = api_market_application.market_attribute_responses.reload
          expect(responses.map(&:source).uniq).to eq(['manual_after_api_failure'])

          # Verify API statuses in JSONB show failures (only for APIs with market attributes)
          expect(api_market_application.api_fetch_status['insee']['status']).to eq('failed')
          expect(api_market_application.api_fetch_status['qualibat']['status']).to eq('failed')
          expect(api_market_application.api_fetch_status['rne']).to be_nil
          expect(api_market_application.api_fetch_status['dgfip']).to be_nil

          # Then navigate through the status page
          patch "/candidate/market_applications/#{api_market_application.identifier}/api_data_recovery_status"

          expect(response).to redirect_to(
            "/candidate/market_applications/#{api_market_application.identifier}/market_information"
          )
        end
      end

      private

      def verify_api_responses_populated
        responses = load_api_responses
        verify_basic_response_data(responses)
        verify_chiffres_affaires_data(responses[:chiffres_affaires])
      end

      def load_api_responses
        {
          siret: api_market_application.market_attribute_responses.find_by(market_attribute: siret_attribute),
          category: api_market_application.market_attribute_responses.find_by(market_attribute: category_attribute),
          qualibat: api_market_application.market_attribute_responses.find_by(market_attribute: qualibat_attribute),
          chiffres_affaires: api_market_application.market_attribute_responses.find_by(market_attribute: chiffres_affaires_attribute)
        }
      end

      def verify_basic_response_data(responses)
        expect(responses[:siret].text).to eq('41816609600069')
        expect(responses[:category].text).to eq('PME')
        expect(responses[:qualibat].documents).to be_attached
      end

      def verify_chiffres_affaires_data(chiffres_affaires_response)
        expect(chiffres_affaires_response.value['year_1']).to include(
          'turnover' => 500_000,
          'fiscal_year_end' => '2023-12-31'
        )
        expect(chiffres_affaires_response.value['year_2']).to include(
          'turnover' => 450_000,
          'fiscal_year_end' => '2022-12-31'
        )
        expect(chiffres_affaires_response.value['year_3']).to include(
          'turnover' => 400_000,
          'fiscal_year_end' => '2021-12-31'
        )
      end

      def verify_api_fetch_statuses
        expected_statuses = {
          'insee' => { 'status' => 'completed', 'fields_filled' => 2 },
          'qualibat' => { 'status' => 'completed', 'fields_filled' => 1 },
          'dgfip_chiffres_affaires' => { 'status' => 'completed', 'fields_filled' => 1 }
        }

        expected_statuses.each do |api, expected|
          actual = api_market_application.api_fetch_status[api]
          next if actual.nil? # Skip APIs not configured for this test

          expected.each { |key, value| expect(actual[key]).to eq(value) }
        end
      end

      def verify_navigation_through_status_page
        patch "/candidate/market_applications/#{api_market_application.identifier}/api_data_recovery_status"

        expect(response).to redirect_to(
          "/candidate/market_applications/#{api_market_application.identifier}/market_information"
        )
      end
    end

    describe 'PATCH summary step' do
      let(:summary_path) { step_candidate_market_application_path(market_application.identifier, :summary) }

      context 'when completing the wizard' do
        before do
          patch summary_path
        end

        it 'redirects to root' do
          expect(response).to redirect_to(candidate_sync_status_path(market_application.identifier))
        end

        it 'completes the market' do
          market_application.reload
          expect(market_application).to be_completed
        end

        it 'enqueues webhook sync job' do
          expect(MarketApplicationWebhookJob).to have_been_enqueued.with(market_application.id)
        end
      end
    end
  end

  describe 'co_traitant wizard' do
    let(:mandataire_application) do
      create(:market_application, public_market:, siret: '80245139600099', application_mode: :groupement)
    end
    let(:grouping) { create(:grouping, public_market:, mandataire_market_application: mandataire_application) }
    let(:co_traitant_application) do
      create(:market_application, public_market:, siret: '80245139600021', application_mode: :groupement)
    end
    let(:dashboard_path) { grouping_dashboard_candidate_market_application_path(co_traitant_application.identifier) }

    before do
      allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(true)
      allow(SiretValidator).to receive(:valid?).and_return(true)
      create(:grouping_member, :co_traitant, grouping:, siret: co_traitant_application.siret,
        market_application: co_traitant_application, invitation_token: 'draft-token',
        invitation_token_created_at: Time.current)
    end

    it 'redirects to the grouping dashboard with a notice after saving a step' do
      patch step_candidate_market_application_path(co_traitant_application.identifier, :exclusion_criteria),
        params: { draft: '1' },
        headers: edit_session_headers(co_traitant_application)

      expect(response).to redirect_to(dashboard_path)
      expect(flash[:notice]).to eq(I18n.t('candidate.market_applications.draft_saved'))
    end

    it 'leaves the application uncompleted when saving the summary as draft' do
      patch step_candidate_market_application_path(co_traitant_application.identifier, :summary),
        params: { draft: '1' },
        headers: edit_session_headers(co_traitant_application)

      expect(response).to redirect_to(dashboard_path)
      expect(co_traitant_application.reload).not_to be_completed
    end

    it 'offers the draft button on the form steps' do
      get step_candidate_market_application_path(co_traitant_application.identifier, :exclusion_criteria)

      expect(response.body).to include(I18n.t('candidate.shared.save_draft'))
    end

    it 'puts a default submit before the draft button so that Enter does not save a draft' do
      get step_candidate_market_application_path(co_traitant_application.identifier, :exclusion_criteria)

      expect(response.body.index('wizard-nav__default-submit')).to be < response.body.index('name="draft"')
    end

    it 'redirects to the transmission confirmation after completing the summary' do
      patch step_candidate_market_application_path(co_traitant_application.identifier, :summary), headers: edit_session_headers(co_traitant_application)

      expect(response).to redirect_to(candidate_sync_status_path(co_traitant_application.identifier))
      expect(co_traitant_application.reload).to be_completed
    end

    it 'labels the summary submission as a transmission to the mandataire' do
      get step_candidate_market_application_path(co_traitant_application.identifier, :summary)

      expect(response.body).to include(I18n.t('button.submit_to_mandataire'))
    end

    context 'once the co_traitant has transmitted its application to the mandataire' do
      before do
        co_traitant_application.complete!
        co_traitant_application.grouping_member.mark_completed!
        mandataire_application.update!(user: create(:user, email: 'mandataire@example.com'))
      end

      it 'can still open its form to edit it' do
        get step_candidate_market_application_path(co_traitant_application.identifier, :exclusion_criteria)

        expect(response).to have_http_status(:ok)
      end

      it 'moves the co_traitant back to in progress as soon as it saves a step' do
        patch step_candidate_market_application_path(co_traitant_application.identifier, :market_information), headers: edit_session_headers(co_traitant_application)

        expect(co_traitant_application.grouping_member.reload).to be_status_in_progress
      end

      it 'notifies the mandataire of the modification when transmitting again' do
        expect do
          patch step_candidate_market_application_path(co_traitant_application.identifier, :summary), headers: edit_session_headers(co_traitant_application)
        end.to have_enqueued_mail(GroupingMemberCompletionMailer, :modified)

        expect(response).to redirect_to(candidate_sync_status_path(co_traitant_application.identifier))
      end
    end

    context 'once the mandataire has submitted the grouping' do
      before { grouping.update!(submitted_at: Time.current, submission_mode: :partial) }

      it 'redirects to the locked screen instead of the form' do
        get step_candidate_market_application_path(co_traitant_application.identifier, :market_information)

        expect(response).to redirect_to(locked_candidate_market_application_path(co_traitant_application.identifier))
      end

      it 'refuses any modification of the form' do
        patch step_candidate_market_application_path(co_traitant_application.identifier, :exclusion_criteria),
          params: { draft: '1' }

        expect(response).to redirect_to(locked_candidate_market_application_path(co_traitant_application.identifier))
      end
    end
  end

  describe 'once the market deadline is over' do
    before { public_market.update_column(:deadline, 1.day.ago) }

    it 'redirects an application still being filled to the deadline passed screen' do
      get step_candidate_market_application_path(market_application.identifier, :exclusion_criteria)

      expect(response).to redirect_to(deadline_passed_candidate_market_application_path(market_application.identifier))
    end
  end

  describe 'summary submission label' do
    it 'asks the mandataire to confirm its application information' do
      allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(true)
      allow(SiretValidator).to receive(:valid?).and_return(true)
      mandataire_application = create(:market_application, public_market:, siret: '80245139600099', application_mode: :groupement)
      grouping = create(:grouping, public_market:, mandataire_market_application: mandataire_application)
      create(:grouping_member, :co_traitant, grouping:, siret: '80245139600021',
        invitation_token: 'co-traitant-token', invitation_token_created_at: Time.current)

      get step_candidate_market_application_path(mandataire_application.identifier, :summary)

      expect(response).to have_http_status(:ok)
      body = CGI.unescapeHTML(response.body)
      expect(body).to include(I18n.t('button.submit_summary_mandataire'))
      expect(body).not_to include(I18n.t('button.submit_summary'))
    end

    it 'transmits only these application information for a solo application alongside a grouping' do
      allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(true)
      allow(SiretValidator).to receive(:valid?).and_return(true)
      market_application.update!(application_mode: :solo, user: candidate_user)
      mandataire_application = create(:market_application, public_market:, siret: market_application.siret,
        application_mode: :groupement, user: candidate_user)
      create(:grouping, public_market:, mandataire_market_application: mandataire_application)

      get step_candidate_market_application_path(market_application.identifier, :summary)

      expect(response).to have_http_status(:ok)
      body = CGI.unescapeHTML(response.body)
      expect(body).to include(I18n.t('button.submit_summary_solo_with_grouping'))
      expect(body).not_to include(I18n.t('button.submit_summary'))
      expect(body).not_to include(I18n.t('button.submit_summary_mandataire'))
    end

    it 'keeps the transmission label for a solo application' do
      get step_candidate_market_application_path(market_application.identifier, :summary)

      expect(response).to have_http_status(:ok)
      body = CGI.unescapeHTML(response.body)
      expect(body).to include(I18n.t('button.submit_summary'))
      expect(body).not_to include(I18n.t('button.submit_summary_mandataire'))
    end
  end

  describe 'draft for a solo application' do
    it 'ignores a draft request and follows the normal wizard' do
      patch step_candidate_market_application_path(market_application.identifier, :exclusion_criteria),
        params: { draft: '1' }

      expect(response).not_to redirect_to(grouping_dashboard_candidate_market_application_path(market_application.identifier))
      expect(flash[:notice]).not_to eq(I18n.t('candidate.market_applications.draft_saved'))
    end

    it 'is not offered' do
      get step_candidate_market_application_path(market_application.identifier, :exclusion_criteria)

      expect(response.body).not_to include(I18n.t('candidate.shared.save_draft'))
    end
  end

  describe 'DELETE /candidate/market_applications/:identifier' do
    context 'when the groupement feature flag is enabled and no mode has been chosen yet' do
      before { allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(true) }

      it 'still allows deleting the application instead of redirecting to the mode choice screen' do
        delete candidate_market_application_path(market_application.identifier)

        expect(response).not_to redirect_to(
          application_mode_candidate_market_application_path(market_application.identifier)
        )
      end
    end
  end

  private

  def expect_correct_redirect_for_step(step, idx, identifier)
    if step == :summary
      expect(response).to redirect_to(candidate_sync_status_path(identifier))
    else
      next_step = STEPS[idx + 1]
      expect(response).to redirect_to("/candidate/market_applications/#{identifier}/#{next_step}") if next_step
    end
  end
end
