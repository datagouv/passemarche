# frozen_string_literal: true

require 'rails_helper'

RSpec.describe MarketApplicationStepUpdateService do
  include ApiResponses::InseeResponses
  include ApiResponses::RneResponses

  let(:public_market) { create(:public_market, :completed) }
  let(:market_application) { create(:market_application, public_market:, siret: '41816609600069') }
  let(:access) { build(:market_application_access, market_application:) }
  let(:token) { 'test_token_123' }
  let(:base_url) { 'https://entreprise.api.gouv.fr/' }

  before do
    allow(Rails.application.credentials).to receive(:api_entreprise).and_return(
      OpenStruct.new(base_url:, token:)
    )
  end

  describe '.call' do
    context 'with api_data_recovery_status step' do
      let(:params) { {} }

      it 'returns success' do
        result = described_class.call(market_application, :api_data_recovery_status, params, access:)

        expect(result[:success]).to be true
      end

      it 'has no flash messages' do
        result = described_class.call(market_application, :api_data_recovery_status, params, access:)

        expect(result[:flash_messages]).to be_empty
      end

      it 'is a simple passthrough (API calls happen in background jobs)' do
        # API calls are enqueued by CompanyIdentificationsController
        result = described_class.call(market_application, :api_data_recovery_status, params, access:)

        expect(result[:success]).to be true
        expect(result[:market_application]).to eq(market_application)
      end
    end

    context 'with market_information step for a grouping member' do
      let(:market_application) { create(:market_application, public_market:, application_mode: :groupement) }

      before { create(:grouping, public_market:, mandataire_market_application: market_application) }

      it 'marks the member as in progress' do
        described_class.call(market_application, :market_information, {}, access:)

        expect(market_application.grouping_member.reload).to be_status_in_progress
      end

      it 'keeps a transmitted member completed when the mandataire only goes through the step' do
        member = market_application.grouping_member
        member.update!(status: :completed)

        described_class.call(market_application, :market_information, {},
          access: build(:market_application_access, :delegated, market_application:))

        expect(member.reload).to be_status_completed
        expect(member.mandataire_edited_at).to be_nil
      end
    end

    context 'when saving as draft' do
      context 'when the application belongs to a grouping member' do
        let(:market_application) { create(:market_application, public_market:, application_mode: :groupement) }

        before { create(:grouping, public_market:, mandataire_market_application: market_application) }

        it 'saves a generic step and flags the result as draft' do
          result = described_class.call(market_application, :contact, {}, draft: true, access:)

          expect(result[:success]).to be true
          expect(result[:draft]).to be true
        end

        it 'warns that the draft could not be saved when the step is invalid' do
          allow(market_application).to receive(:save).and_return(false)

          result = described_class.call(market_application, :contact, {}, draft: true, access:)

          expect(result[:success]).to be false
          expect(result[:flash_messages][:alert]).to eq(I18n.t('candidate.market_applications.draft_failed'))
        end

        it 'refuses to save the step once the grouping has been submitted' do
          market_application.grouping_member.grouping.update!(submitted_at: Time.current)

          result = described_class.call(market_application, :contact, {}, draft: true, access:)

          expect(result[:success]).to be false
          expect(market_application.grouping_member.reload).not_to be_status_in_progress
        end

        context 'when a transmitted member adds a file to a step that fails validation' do
          let(:market_attribute) do
            create(:market_attribute, :file_upload, subcategory_key: 'contact', public_markets: [public_market])
          end
          let!(:response) do
            create(:market_attribute_response_file_upload, market_application:, market_attribute:)
          end
          let(:blob) do
            ActiveStorage::Blob.create_and_upload!(
              io: StringIO.new('test content'),
              filename: 'test.pdf',
              content_type: 'application/pdf'
            )
          end
          let(:params) do
            ActionController::Parameters.new(
              market_attribute_responses_attributes: {
                '0' => {
                  'id' => response.id.to_s,
                  'market_attribute_id' => market_attribute.id.to_s,
                  'type' => 'FileUpload',
                  'files' => [blob.signed_id]
                }
              }
            ).permit!
          end

          before do
            market_application.grouping_member.update!(status: :completed)
            allow(market_application).to receive(:save).and_return(false)
          end

          it 'keeps neither the new file nor the status change' do
            described_class.call(market_application, :contact, params, draft: true, access:)

            expect(response.reload.documents).to be_empty
            expect(market_application.grouping_member.reload).to be_status_completed
          end
        end

        it 'does not complete the application from the summary' do
          result = described_class.call(market_application, :summary, {}, draft: true, access:)

          expect(result[:draft]).to be true
          expect(result[:completed]).to be_nil
          expect(market_application.reload).not_to be_completed
        end
      end
    end

    context 'when the mandataire saves a step of a transmitted co_traitant form' do
      let(:grouping) { create(:grouping, public_market:, mandataire_market_application: create(:market_application, public_market:, siret: '73282932000074', application_mode: :groupement)) }
      let(:market_application) do
        create(:market_application, :completed, public_market:, siret: '35600000000048', application_mode: :groupement)
      end
      let!(:member) do
        create(:grouping_member, :co_traitant, grouping:, siret: '35600000000048', market_application:, status: :completed)
      end
      let(:market_attribute) do
        create(:market_attribute, :text_input, subcategory_key: 'contact', category_key: 'contact', public_markets: [public_market])
      end
      let!(:response) do
        create(:market_attribute_response_text_input, market_application:, market_attribute:, value: { 'text' => 'Avant' })
      end
      let(:delegated_access) { build(:market_application_access, :delegated, market_application:) }

      before { allow(SiretValidator).to receive(:valid?).and_return(true) }

      def save_contact(text, draft: false)
        params = ActionController::Parameters.new(
          market_attribute_responses_attributes: {
            '0' => { 'id' => response.id.to_s, 'market_attribute_id' => market_attribute.id.to_s, 'type' => 'TextInput', 'text' => text }
          }
        ).permit!
        described_class.call(market_application, :contact, params, access: delegated_access, draft:)
      end

      it 'tells the co_traitant right away when the mandataire saves the change as draft' do
        expect { save_contact('Après', draft: true) }.to have_enqueued_mail(GroupingFormEditedMailer, :edited)
        expect(member.reload.mandataire_edited_at).to be_nil
      end

      it 'tells the co_traitant when the mandataire leaves the summary as draft after a change' do
        save_contact('Après')

        expect { described_class.call(market_application, :summary, {}, access: delegated_access, draft: true) }
          .to have_enqueued_mail(GroupingFormEditedMailer, :edited)
      end

      it 'waits for the end of the edit session when the mandataire goes on to the next step' do
        expect { save_contact('Après') }.to have_enqueued_job(NotifyCoTraitantOfMandataireEditJob).with(member.id)
      end

      it 'does not tell the co_traitant before the end of the edit session' do
        expect { save_contact('Après') }.not_to have_enqueued_mail(GroupingFormEditedMailer)
      end

      it 'tells nobody when the draft could not be saved' do
        allow(market_application).to receive(:save).and_return(false)

        expect { save_contact('Après', draft: true) }.not_to have_enqueued_mail(GroupingFormEditedMailer)
      end

      it 'keeps the earlier edits of the mandataire for the end of the session when the draft could not be saved' do
        member.update!(mandataire_edited_at: 1.minute.ago)
        allow(market_application).to receive(:save).and_return(false)

        expect { save_contact('Après', draft: true) }.not_to have_enqueued_mail(GroupingFormEditedMailer)
        expect(member.reload.mandataire_edited_at).to be_present
      end

      it 'records the edit and sends the member back in progress when an answer changed' do
        save_contact('Après')

        expect(member.reload.mandataire_edited_at).to be_present
        expect(member).to be_status_in_progress
      end

      it 'keeps the member completed while the mandataire only goes through the step' do
        save_contact('Avant')

        expect(member.reload).to be_status_completed
      end

      it 'records the edit when the mandataire only adds a document to an answer that already has one' do
        file_attribute = create(:market_attribute, :file_upload, subcategory_key: 'contact', category_key: 'contact',
          public_markets: [public_market])
        file_response = create(:market_attribute_response_file_upload, market_application:, market_attribute: file_attribute)
        file_response.documents.attach(io: StringIO.new('premier'), filename: 'attestation.pdf', content_type: 'application/pdf')
        blob = ActiveStorage::Blob.create_and_upload!(io: StringIO.new('contenu'), filename: 'kbis.pdf', content_type: 'application/pdf')
        params = ActionController::Parameters.new(
          market_attribute_responses_attributes: {
            '0' => { 'id' => file_response.id.to_s, 'market_attribute_id' => file_attribute.id.to_s, 'type' => 'FileUpload',
                     'files' => [blob.signed_id] }
          }
        ).permit!

        described_class.call(market_application, :contact, params, access: delegated_access)

        expect(member.reload.mandataire_edited_at).to be_present
      end

      it 'records nothing when the mandataire only goes through the step' do
        save_contact('Avant')

        expect(member.reload.mandataire_edited_at).to be_nil
      end
    end

    context 'with generic step' do
      let(:step) { :contact }

      it 'returns success when validation passes' do
        result = described_class.call(market_application, step, {}, access:)

        expect(result[:success]).to be true
      end

      it 'reloads responses after save' do
        expect(market_application.market_attribute_responses).to receive(:reload)

        described_class.call(market_application, step, {}, access:)
      end

      context 'when a response already exists but form submits with blank id' do
        let(:market_attribute) do
          create(:market_attribute, :radio_with_file_and_text,
            subcategory_key: step.to_s,
            category_key: 'test_category')
        end

        let!(:existing_response) do
          create(:market_attribute_response_radio_with_file_and_text,
            market_application:,
            market_attribute:,
            value: { 'radio_choice' => 'no' })
        end

        let(:params) do
          ActionController::Parameters.new(
            market_attribute_responses_attributes: {
              '0' => {
                'id' => '',
                'market_attribute_id' => market_attribute.id.to_s,
                'type' => 'RadioWithFileAndText',
                'radio_choice' => 'yes',
                'text' => ''
              }
            }
          ).permit!
        end

        before do
          public_market.market_attributes << market_attribute
        end

        it 'updates the existing response instead of raising a unique constraint error' do
          result = described_class.call(market_application, step, params, access:)

          expect(result[:success]).to be true
          expect(existing_response.reload.value['radio_choice']).to eq('yes')
        end
      end
    end

    context 'with summary step' do
      before do
        allow(CompleteMarketApplication).to receive(:call)
          .and_return(double(success?: true))
      end

      it 'calls CompleteMarketApplication organizer' do
        expect(CompleteMarketApplication).to receive(:call).with(market_application:)

        described_class.call(market_application, :summary, {}, access:)
      end

      it 'returns a completed success' do
        result = described_class.call(market_application, :summary, {}, access:)

        expect(result[:success]).to be true
        expect(result[:completed]).to be true
      end

      context 'when the application belongs to a grouping member' do
        let(:market_application) { create(:market_application, public_market:, application_mode: :groupement) }

        before { create(:grouping, public_market:, mandataire_market_application: market_application) }

        it 'completes the application and its grouping member' do
          result = described_class.call(market_application, :summary, {}, access:)

          expect(result[:completed]).to be true
          expect(market_application.grouping_member.reload).to be_status_completed
        end
      end

      context 'when completion fails' do
        before do
          allow(CompleteMarketApplication).to receive(:call)
            .and_return(double(success?: false, message: 'Completion error'))
        end

        it 'returns failure' do
          result = described_class.call(market_application, :summary, {}, access:)

          expect(result[:success]).to be false
        end

        it 'includes error message in flash' do
          result = described_class.call(market_application, :summary, {}, access:)

          expect(result[:flash_messages][:alert]).to eq('Completion error')
        end
      end

      context 'when an exception occurs' do
        before do
          allow(CompleteMarketApplication).to receive(:call)
            .and_raise(ActiveRecord::RecordInvalid.new(market_application))
        end

        it 'returns failure' do
          result = described_class.call(market_application, :summary, {}, access:)

          expect(result[:success]).to be false
        end

        it 'logs the error' do
          expect(Rails.logger).to receive(:error)
            .with(/Error completing market application/)

          described_class.call(market_application, :summary, {}, access:)
        end

        it 'includes generic error message in flash' do
          result = described_class.call(market_application, :summary, {}, access:)

          expect(result[:flash_messages][:alert]).to be_present
        end
      end
    end
  end
end
