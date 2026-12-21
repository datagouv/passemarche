# frozen_string_literal: true

require 'rails_helper'

RSpec.describe GenerateAttestationPdf, type: :interactor do
  def normalize_apostrophes(text)
    text.gsub('&#39;', "'").tr("\u2019", "'")
  end

  def capture_html
    allow_any_instance_of(WickedPdf).to receive(:pdf_from_string).and_call_original
    allow_any_instance_of(WickedPdf).to receive(:pdf_from_string) do |_instance, html_content, _options|
      yield(html_content)
      'fake pdf content'
    end
    subject
  end

  before do
    allow_any_instance_of(WickedPdf).to receive(:pdf_from_string).and_return('fake pdf content')
    allow(PdfWatermarkService).to receive(:call) { |pdf_content| pdf_content }
  end
  let(:market_application) { create(:market_application) }

  describe '.call' do
    subject { described_class.call(market_application:) }

    context 'when no attestation is attached' do
      it 'succeeds' do
        expect(subject).to be_success
      end

      it 'attaches an attestation PDF to the market application' do
        subject
        expect(market_application.attestation).to be_attached
        expect(market_application.attestation.content_type).to eq('application/pdf')
        expect(market_application.attestation.filename.to_s).to include("attestation_FT#{market_application.identifier}")
      end

      it 'sets the attestation in the context' do
        result = subject
        expect(result.attestation).to eq(market_application.attestation)
      end

      it 'applies the watermark overlay via PdfWatermarkService' do
        subject

        expect(PdfWatermarkService).to have_received(:call).with(instance_of(String))
      end

      it 'generates PDF with "Attestation de candidature" header' do
        allow_any_instance_of(WickedPdf).to receive(:pdf_from_string).and_call_original
        allow_any_instance_of(WickedPdf).to receive(:pdf_from_string) do |_instance, html_content, _options|
          expect(html_content).to include('Attestation de candidature')
          'fake pdf content'
        end

        subject
      end

      it 'hides API-sourced data (auto) from the PDF content' do
        # Create a text input market attribute
        market_attribute = create(:market_attribute,
          :text_input,
          key: 'test_field',
          public_markets: [market_application.public_market])

        # Create a response with source: :auto (API-sourced data)
        create(:market_attribute_response_text_input,
          market_application:,
          market_attribute:,
          text: 'API sourced value should be hidden',
          source: :auto)

        market_application.reload

        # Mock WickedPdf to capture HTML content
        allow_any_instance_of(WickedPdf).to receive(:pdf_from_string).and_call_original
        allow_any_instance_of(WickedPdf).to receive(:pdf_from_string) do |_instance, html_content, _options|
          # Verify API-sourced data is NOT present in candidate attestation
          expect(html_content).not_to include('API sourced value should be hidden')
          'fake pdf content'
        end

        subject
      end

      it 'shows manually-entered data in the PDF content' do
        market_attribute = create(:market_attribute,
          :text_input,
          key: 'test_field',
          public_markets: [market_application.public_market])

        create(:market_attribute_response_text_input,
          market_application:,
          market_attribute:,
          text: 'Manual value should be visible',
          source: :manual)

        market_application.reload

        allow_any_instance_of(WickedPdf).to receive(:pdf_from_string).and_call_original
        allow_any_instance_of(WickedPdf).to receive(:pdf_from_string) do |_instance, html_content, _options|
          expect(html_content).to include('Manual value should be visible')
          'fake pdf content'
        end

        subject
      end

      context 'with motifs_exclusion category' do
        let(:market_application) { create(:market_application, attests_no_exclusion_motifs: true) }

        before do
          create(:market_attribute,
            :text_input,
            key: 'test_motif_field',
            category_key: 'motifs_exclusion',
            subcategory_key: 'motifs_exclusion_fiscales_et_sociales',
            public_markets: [market_application.public_market])
        end

        it 'includes candidate attestation block when attests_no_exclusion_motifs is true' do
          allow_any_instance_of(WickedPdf).to receive(:pdf_from_string).and_call_original
          allow_any_instance_of(WickedPdf).to receive(:pdf_from_string) do |_instance, html_content, _options|
            expect(html_content).to include('Les motifs d&#39;exclusion')
            normalized_content = normalize_apostrophes(html_content)
            expected_text = normalize_apostrophes("J'atteste sur l'honneur que mon entreprise n'est concernée par aucun motif d'exclusion.")
            expect(normalized_content).to include(expected_text)
            'fake pdf content'
          end

          subject
        end

        it 'includes candidate attestation block when attests_no_exclusion_motifs is false' do
          market_application.update!(attests_no_exclusion_motifs: false)

          allow_any_instance_of(WickedPdf).to receive(:pdf_from_string).and_call_original
          allow_any_instance_of(WickedPdf).to receive(:pdf_from_string) do |_instance, html_content, _options|
            expect(html_content).to include('Les motifs d&#39;exclusion')
            expect(html_content).to include('L&#39;attestation sur l&#39;honneur est manquante.')
            'fake pdf content'
          end

          subject
        end
      end
    end

    context 'with lots' do
      let(:lot1) { create(:lot, public_market: market_application.public_market, name: 'Fournitures bureau', position: 1, cpv_code: '30192000-1') }
      let(:lot2) { create(:lot, public_market: market_application.public_market, name: 'Mobilier', position: 2, cpv_code: nil) }

      before do
        create(:market_application_lot, market_application:, lot: lot1)
        create(:market_application_lot, market_application:, lot: lot2)
      end

      it 'includes the lots summary with lot tags' do
        capture_html do |html|
          expect(html).to include('Liste des lots concernés par la candidature')
          expect(html).to include('Lot 1')
          expect(html).to include('Lot 2')
        end
      end

      it 'includes the annex notice' do
        capture_html do |html|
          expect(html).to include('figure en annexe de l&#39;attestation de candidature.')
        end
      end

      it 'includes the detailed lots table with lot names' do
        capture_html do |html|
          expect(html).to include('Annexes')
          expect(html).to include('Liste détaillée des lots concernés par la candidature')
          expect(html).to include('Fournitures bureau')
          expect(html).to include('Mobilier')
        end
      end

      it 'includes the CPV code when present' do
        capture_html do |html|
          expect(html).to include('30192000-1')
        end
      end

      it 'shows "Non renseigné" when CPV is absent' do
        capture_html do |html|
          expect(html).to include('Non renseigné')
        end
      end
    end

    context 'with lots of several types' do
      let!(:works_type) { MarketType.find_or_create_by!(code: 'works') }
      let!(:services_type) { MarketType.find_or_create_by!(code: 'services') }
      let(:public_market) { create(:public_market, :completed, market_type_codes: %w[works services]) }
      let(:lot_works) { create(:lot, public_market:, market_type: works_type) }
      let(:lot_services) { create(:lot, public_market:, market_type: services_type) }
      let(:market_application) { create(:market_application, public_market:) }

      before do
        public_market.add_market_attributes([
          create(:market_attribute, key: 'legend_common_field', category_key: 'legend_cat', subcategory_key: 'legend_sub',
            market_types: [works_type, services_type]),
          create(:market_attribute, key: 'legend_works_field', category_key: 'legend_cat', subcategory_key: 'legend_sub',
            market_types: [works_type])
        ])
        market_application.lots = [lot_works, lot_services]
      end

      it 'explains only the badges shown in the attestation' do
        capture_html do |html|
          expect(html).to include(I18n.t('shared.scope_legend.title'))
          expect(html).to include(ERB::Util.html_escape(I18n.t('shared.scope_legend.explanations.commun')))
          expect(html).to include(ERB::Util.html_escape(I18n.t('shared.scope_legend.explanations.works')))
          expect(html).not_to include(ERB::Util.html_escape(I18n.t('shared.scope_legend.explanations.services')))
        end
      end
    end

    context 'with lots of a single type' do
      let!(:works_type) { MarketType.find_or_create_by!(code: 'works') }
      let(:public_market) { create(:public_market, :completed, market_type_codes: %w[works]) }
      let(:market_application) { create(:market_application, public_market:) }

      before do
        public_market.add_market_attributes([
          create(:market_attribute, key: 'legend_works_only_field', category_key: 'legend_cat', subcategory_key: 'legend_sub',
            market_types: [works_type])
        ])
        market_application.lots = create_list(:lot, 2, public_market:, market_type: works_type)
      end

      it 'shows no badge legend' do
        capture_html do |html|
          expect(html).not_to include(I18n.t('shared.scope_legend.title'))
        end
      end
    end

    context 'without lots' do
      it 'does not include the lots summary section' do
        capture_html do |html|
          expect(html).not_to include('Liste des lots concernés par la candidature')
          expect(html).not_to include('Liste détaillée des lots concernés par la candidature')
        end
      end
    end

    context 'when attestation is already attached' do
      before { market_application.attestation.attach(io: StringIO.new('test'), filename: 'test.pdf', content_type: 'application/pdf') }

      it 'fails' do
        expect(subject).to be_failure
      end

      it 'provides error message' do
        expect(subject.message).to eq('Attestation déjà générée')
      end
    end
  end
end
