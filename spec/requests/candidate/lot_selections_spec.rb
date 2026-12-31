# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Candidate::LotSelections', type: :request do
  include ActiveJob::TestHelper

  let(:editor) { create(:editor) }
  let(:public_market) { create(:public_market, :completed, editor:) }
  let(:market_application) { create(:market_application, public_market:, siret: '73282932000074') }
  let(:user) { create(:user) }
  let!(:lot) { create(:lot, public_market:, name: 'Lot 1') }

  before do
    allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(false)
    sign_in_as_candidate(user, market_application)
  end

  describe 'GET /candidate/market_applications/:identifier/lot_selection' do
    context 'when the groupement feature flag is enabled and no mode has been chosen yet' do
      before { allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(true) }

      it 'redirects to the application mode choice screen instead of rendering the step' do
        get lot_selection_candidate_market_application_path(market_application.identifier)

        expect(response).to redirect_to(
          application_mode_candidate_market_application_path(market_application.identifier)
        )
      end
    end

    context 'when the market_application belongs to a co_traitant' do
      let(:mandataire_application) { create(:market_application, public_market:, application_mode: :groupement) }
      let(:grouping) { create(:grouping, public_market:, mandataire_market_application: mandataire_application) }
      let(:market_application) do
        create(:market_application, public_market:, siret: '80245139601003', application_mode: :groupement)
      end
      let!(:other_lot) { create(:lot, public_market:, name: 'Lot hors périmètre') }

      before do
        allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(true)
        mandataire_application.lots << lot
        create(:grouping_member, :co_traitant, grouping:, market_application:, siret: market_application.siret)
      end

      it 'only lists lots within the groupement scope' do
        get lot_selection_candidate_market_application_path(market_application.identifier)

        expect(response.body).to include(lot.name)
        expect(response.body).not_to include(other_lot.name)
      end

      it 'uses the co_traitant specific wording' do
        get lot_selection_candidate_market_application_path(market_application.identifier)

        expect(response.body).to include(I18n.t('candidate.lot_selection.co_traitant_title'))
        expect(response.body).to include(I18n.t('candidate.lot_selection.co_traitant_subtitle'))
      end

      it 'shows the groupement-specific how it works steps on first display, before any lot is saved' do
        get lot_selection_candidate_market_application_path(market_application.identifier)

        expect(response.body).to include(I18n.t('candidate.lot_selection.co_traitant_how_it_works_step_1'))
      end

      context 'when the mandataire changed the lots after the invitation' do
        let!(:added_lot) { create(:lot, public_market:, name: 'Lot ajouté') }

        before do
          market_application.grouping_member.update!(invitation_token_created_at: Time.current, status: :completed)
          market_application.update!(lot_ids: [lot.id])
          travel_to(1.minute.from_now) { mandataire_application.lots << added_lot }
        end

        it 'shows the added lot with the new badge until the selection is validated' do
          get lot_selection_candidate_market_application_path(market_application.identifier, edit: 1)

          rendered = Nokogiri::HTML(response.body)
          expect(rendered.at_css("label[for='lot_#{added_lot.id}']").text).to include(I18n.t('candidate.lot_selection.new_lot_badge'))
          expect(rendered.at_css("label[for='lot_#{lot.id}']").text).not_to include(I18n.t('candidate.lot_selection.new_lot_badge'))
        end
      end

      context 'when the co_traitant chose a lot it already carries after losing its lots' do
        before do
          market_application.update!(lot_ids: [lot.id], completed_at: 1.day.ago)
          market_application.grouping_member.update!(status: :to_complete)
          mandatory_attribute = create(:market_attribute, :text_input, :mandatory, public_markets: [public_market])
          MarketAttributeResponse::TextInput.create!(market_application:, market_attribute: mandatory_attribute,
            value: { text: 'ACME Corp' })
        end

        it 'does not ask to send again an application that was never sent' do
          market_application.update!(completed_at: nil)

          get lot_selection_candidate_market_application_path(market_application.identifier)

          body = Nokogiri::HTML(response.body)
          expect(body.text).not_to include(I18n.t('candidate.lot_selection.retransmission_title'))
          expect(body.text).not_to include(I18n.t('candidate.lot_selection.verify_and_transmit'))
        end

        it 'offers to check and send the application again' do
          get lot_selection_candidate_market_application_path(market_application.identifier)

          body = Nokogiri::HTML(response.body)
          expect(body.text).to include(I18n.t('candidate.lot_selection.retransmission_title'))
          expect(body.at_css("a[href='#{step_candidate_market_application_path(market_application.identifier, :summary)}']").text)
            .to include(I18n.t('candidate.lot_selection.verify_and_transmit'))
        end
      end

      context 'when the co_traitant has no lot left' do
        before { market_application.grouping_member.update!(status: :to_complete, lots_removed_at: Time.current) }

        it 'explains that another lot must be chosen' do
          get lot_selection_candidate_market_application_path(market_application.identifier)

          expect(Nokogiri::HTML(response.body).text).to include(I18n.t('candidate.grouping_dashboard.lots_alerts.no_lot_left.body'))
        end
      end

      context 'when lots are already saved' do
        before { market_application.lots << lot }

        it 'still shows the groupement-specific how it works steps on the recap screen' do
          get lot_selection_candidate_market_application_path(market_application.identifier)

          expect(response.body).to include(I18n.t('candidate.lot_selection.co_traitant_how_it_works_step_1'))
        end
      end
    end

    context 'when the lots were transmitted by the platform' do
      let(:market_application) do
        create(:market_application, public_market:, siret: '73282932000074', lots: [lot], lots_locked: true)
      end

      it 'shows the transmitted lots without offering to edit them' do
        get lot_selection_candidate_market_application_path(market_application.identifier, edit: 1)

        expect(response.body).to include(lot.name)
        expect(response.body).not_to include(I18n.t('candidate.lot_selection.edit_lots'))
        expect(response.body).not_to include('market_application[lot_ids][]')
      end

      it 'tells the candidate to change the lots on the platform' do
        get lot_selection_candidate_market_application_path(market_application.identifier)

        expect(response.body).to include(I18n.t('shared.platform_lots_notices.locked'))
      end

      it 'warns the candidate when the platform added a new lot type' do
        market_application.update!(lots_changed_by_platform_at: Time.current)

        get lot_selection_candidate_market_application_path(market_application.identifier)

        expect(response.body).to include(I18n.t('shared.platform_lots_notices.new_lot_types'))
      end
    end

    context 'when the market_application belongs to a co_traitant of a solidaire grouping' do
      let(:mandataire_application) { create(:market_application, public_market:, application_mode: :groupement) }
      let(:grouping) do
        create(:grouping, public_market:, mandataire_market_application: mandataire_application, legal_type: :solidaire)
      end
      let(:market_application) do
        create(:market_application, public_market:, siret: '80245139601003', application_mode: :groupement)
      end

      before do
        allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(true)
        mandataire_application.lots << lot
        create(:grouping_member, :co_traitant, grouping:, market_application:, siret: market_application.siret)
      end

      it "shows the recap with the mandataire's lots" do
        get lot_selection_candidate_market_application_path(market_application.identifier)

        expect(response.body).to include(I18n.t('candidate.lot_selection.lots_list_title'))
        expect(response.body).to include(lot.name)
      end

      it 'does not offer to edit the lots' do
        get lot_selection_candidate_market_application_path(market_application.identifier)

        expect(response.body).not_to include(I18n.t('candidate.lot_selection.edit_lots'))
      end

      it 'asks to complete the application once a new typology is added, even if the form was started' do
        market_application.grouping_member.update!(status: :to_complete)
        attribute = create(:market_attribute, :text_input, public_markets: [public_market])
        MarketAttributeResponse::TextInput.create!(market_application:, market_attribute: attribute, value: { text: 'ACME Corp' })

        get lot_selection_candidate_market_application_path(market_application.identifier)

        button = Nokogiri::HTML(response.body)
          .at_css("a[href='#{step_candidate_market_application_path(market_application.identifier, :api_data_recovery_status)}']")
        expect(button.text.strip).to eq(I18n.t('candidate.lot_selection.start'))
      end

      it 'keeps the recap when the edit screen is requested' do
        get lot_selection_candidate_market_application_path(market_application.identifier, edit: 1)

        expect(response.body).not_to include('market_application[lot_ids][]')
      end
    end
  end

  describe 'PATCH /candidate/market_applications/:identifier/lot_selection' do
    it 'saves lot selection and redirects to preparation page' do
      patch lot_selection_candidate_market_application_path(market_application.identifier),
        params: { market_application: { lot_ids: [lot.id] } }

      expect(response).to redirect_to(
        lot_selection_candidate_market_application_path(market_application.identifier)
      )
      expect(market_application.reload.lot_ids).to include(lot.id)
    end

    it 'does not enqueue FetchApiDataCoordinatorJob' do
      expect do
        patch lot_selection_candidate_market_application_path(market_application.identifier),
          params: { market_application: { lot_ids: [lot.id] } }
      end.not_to have_enqueued_job(FetchApiDataCoordinatorJob)
    end

    context 'when the market_application belongs to a co_traitant' do
      let(:mandataire_application) { create(:market_application, public_market:, application_mode: :groupement) }
      let(:grouping) { create(:grouping, public_market:, mandataire_market_application: mandataire_application) }
      let(:market_application) do
        create(:market_application, public_market:, siret: '80245139601003', application_mode: :groupement)
      end
      let!(:other_lot) { create(:lot, public_market:, name: 'Lot hors périmètre') }

      before do
        allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(true)
        mandataire_application.lots << lot
        create(:grouping_member, :co_traitant, grouping:, market_application:, siret: market_application.siret)
      end

      it 'accepts a lot within the groupement scope' do
        patch lot_selection_candidate_market_application_path(market_application.identifier),
          params: { market_application: { lot_ids: [lot.id] } },
          headers: edit_session_headers(market_application)

        expect(market_application.reload.lot_ids).to contain_exactly(lot.id)
      end

      it 'redirects to the lot selection recap screen, like solo and mandataire applications' do
        patch lot_selection_candidate_market_application_path(market_application.identifier),
          params: { market_application: { lot_ids: [lot.id] } },
          headers: edit_session_headers(market_application)

        expect(response).to redirect_to(
          lot_selection_candidate_market_application_path(market_application.identifier)
        )
      end

      it 'rejects a lot outside the groupement scope' do
        patch lot_selection_candidate_market_application_path(market_application.identifier),
          params: { market_application: { lot_ids: [other_lot.id] } },
          headers: edit_session_headers(market_application)

        expect(response).to have_http_status(:unprocessable_content)
        expect(market_application.reload.lot_ids).to be_empty
      end

      it 'keeps a co_traitant who had transmitted their form completed when the new lots need no additional information' do
        market_application.update!(lot_ids: [lot.id])
        market_application.complete!
        market_application.grouping_member.mark_completed!

        patch lot_selection_candidate_market_application_path(market_application.identifier),
          params: { market_application: { lot_ids: [lot.id] } },
          headers: edit_session_headers(market_application)

        expect(flash[:alert]).to be_nil
        expect(market_application.grouping_member.reload).to be_status_completed
      end

      it 'remembers when the co_traitant validated its selection' do
        patch lot_selection_candidate_market_application_path(market_application.identifier),
          params: { market_application: { lot_ids: [lot.id] } },
          headers: edit_session_headers(market_application)

        expect(market_application.grouping_member.reload.lots_reviewed_at).to be_present
      end
    end

    context 'when the lots were transmitted by the platform' do
      let(:other_lot) { create(:lot, public_market:, name: 'Lot 2') }
      let(:market_application) do
        create(:market_application, public_market:, siret: '73282932000074', lots: [lot], lots_locked: true)
      end

      it 'keeps the transmitted lots' do
        patch lot_selection_candidate_market_application_path(market_application.identifier),
          params: { market_application: { lot_ids: [other_lot.id] } }

        expect(response).to redirect_to(lot_selection_candidate_market_application_path(market_application.identifier))
        expect(market_application.reload.lots).to contain_exactly(lot)
      end
    end

    context 'when the market_application belongs to the mandataire of a grouping' do
      let(:other_lot) { create(:lot, public_market:, name: 'Lot 2') }
      let(:market_application) do
        create(:market_application, public_market:, siret: '73282932000074', application_mode: :groupement, lots: [lot])
      end
      let(:co_traitant_application) do
        create(:market_application, public_market:, siret: '80245139601003', application_mode: :groupement, lots: [lot])
      end

      before do
        allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(true)
        grouping = create(:grouping, public_market:, mandataire_market_application: market_application)
        create(:grouping_member, :co_traitant, grouping:, market_application: co_traitant_application,
          siret: co_traitant_application.siret, invitation_token_created_at: Time.current)
      end

      it 'keeps the lots, which are only distributed on the lot selection mode screen' do
        patch lot_selection_candidate_market_application_path(market_application.identifier),
          params: { market_application: { lot_ids: [other_lot.id] } }

        expect(response).to redirect_to(lot_selection_candidate_market_application_path(market_application.identifier))
        expect(market_application.reload.lots).to contain_exactly(lot)
        expect(co_traitant_application.reload.lots).to contain_exactly(lot)
      end

      it 'points the lots edit button to the lot selection mode screen' do
        get lot_selection_candidate_market_application_path(market_application.identifier)

        expect(response.body).to include(lot_selection_mode_candidate_market_application_path(market_application.identifier))
      end
    end

    context 'when the market_application is the solo part of a mandataire answering in mixte mode' do
      let(:market_application) do
        create(:market_application, public_market:, siret: '73282932000074', application_mode: :solo, lots: [lot])
      end
      let(:groupement_application) do
        create(:market_application, public_market:, siret: '73282932000074', application_mode: :groupement, user:)
      end
      let(:other_lot) { create(:lot, public_market:, name: 'Lot 2') }

      before do
        allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(true)
        market_application.update!(user:)
        groupement_application.lots << other_lot
        grouping = create(:grouping, public_market:, mandataire_market_application: groupement_application, mixte: true)
        create(:grouping_member, :co_traitant, grouping:, siret: '80245139601003', invitation_token_created_at: Time.current)
      end

      it 'refuses to take a lot already answered as a group' do
        patch lot_selection_candidate_market_application_path(market_application.identifier),
          params: { market_application: { lot_ids: [lot.id, other_lot.id] } }

        expect(response).to redirect_to(lot_selection_candidate_market_application_path(market_application.identifier))
        expect(market_application.reload.lots).to contain_exactly(lot)
      end
    end

    context 'when the market_application belongs to a co_traitant of a solidaire grouping' do
      let(:mandataire_application) { create(:market_application, public_market:, application_mode: :groupement) }
      let(:grouping) do
        create(:grouping, public_market:, mandataire_market_application: mandataire_application, legal_type: :solidaire)
      end
      let(:market_application) do
        create(:market_application, public_market:, siret: '80245139601003', application_mode: :groupement)
      end

      before do
        allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(true)
        mandataire_application.lots << lot
        create(:grouping_member, :co_traitant, grouping:, market_application:, siret: market_application.siret)
      end

      it 'redirects to the recap without saving any lot' do
        patch lot_selection_candidate_market_application_path(market_application.identifier),
          params: { market_application: { lot_ids: [lot.id] } },
          headers: edit_session_headers(market_application)

        expect(response).to redirect_to(lot_selection_candidate_market_application_path(market_application.identifier))
        expect(market_application.reload.lot_ids).to be_empty
      end
    end
  end

  describe 'final submission from the lots recap' do
    before { market_application.lots << lot }

    it 'offers the final submission to a solo candidate' do
      get lot_selection_candidate_market_application_path(market_application.identifier)

      expect(response.body).to include('name="final_submit"')
    end

    context 'when the candidate is a co_traitant' do
      let(:co_traitant_application) do
        create(:market_application, public_market:, siret: '80245139600021', application_mode: :groupement)
      end
      let(:mandataire_application) do
        create(:market_application, public_market:, siret: '80245139600099', application_mode: :groupement)
      end

      before do
        allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(true)
        allow(SiretValidator).to receive(:valid?).and_return(true)
        grouping = create(:grouping, public_market:, mandataire_market_application: mandataire_application)
        create(:grouping_member, :co_traitant, grouping:, siret: co_traitant_application.siret,
          market_application: co_traitant_application, invitation_token_created_at: Time.current)
        co_traitant_application.lots << lot
        sign_in_as_candidate(user, co_traitant_application)
      end

      it 'does not offer the final submission' do
        get lot_selection_candidate_market_application_path(co_traitant_application.identifier)

        expect(response.body).not_to include('name="final_submit"')
        expect(response.body).not_to include(I18n.t('candidate.lot_selection.submit'))
      end

      it 'ignores a forged final submission and keeps the lots' do
        patch lot_selection_candidate_market_application_path(co_traitant_application.identifier),
          params: { final_submit: '1' },
          headers: edit_session_headers(co_traitant_application)

        expect(response).to redirect_to(lot_selection_candidate_market_application_path(co_traitant_application.identifier))
        expect(co_traitant_application.reload).not_to be_completed
        expect(co_traitant_application.lot_ids).to eq([lot.id])
      end
    end
  end
end
