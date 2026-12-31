# frozen_string_literal: true

require 'rails_helper'

RSpec.describe MarketAttributeResponse, type: :model do
  describe 'associations' do
    it { is_expected.to belong_to(:market_application) }
    it { is_expected.to belong_to(:market_attribute) }
  end

  describe 'validations' do
    subject { build(:market_attribute_response) }

    before { allow(subject).to receive(:set_type_from_market_attribute) }

    it 'validates presence and inclusion of type' do
      expect(subject).to validate_presence_of(:type)
      expect(subject).to validate_inclusion_of(:type).in_array(%w[TextInput FileUpload FileOrTextarea])
    end
  end

  describe 'automatic type setting' do
    it 'sets type from market_attribute input_type on create' do
      market_attribute = create(:market_attribute, input_type: 'text_input')
      response = build(:market_attribute_response, market_attribute:, type: nil)

      response.valid?
      expect(response.type).to eq('TextInput')
    end

    it 'does not override existing type' do
      market_attribute = create(:market_attribute, input_type: 'file_upload')
      response = build(:market_attribute_response, market_attribute:, type: 'TextInput')

      response.valid?
      expect(response.type).to eq('TextInput')
    end
  end

  describe 'STI class resolution' do
    it 'finds TextInput class' do
      expect(MarketAttributeResponse.find_sti_class('TextInput')).to eq(MarketAttributeResponse::TextInput)
    end

    it 'finds FileUpload class' do
      expect(MarketAttributeResponse.find_sti_class('FileUpload')).to eq(MarketAttributeResponse::FileUpload)
    end

    it 'find FileOrTextarea class' do
      expect(MarketAttributeResponse.find_sti_class('FileOrTextarea')).to eq(MarketAttributeResponse::FileOrTextarea)
    end

    it 'finds CheckboxWithDocument class' do
      expect(
        MarketAttributeResponse.find_sti_class('CheckboxWithDocument')
      ).to eq(MarketAttributeResponse::CheckboxWithDocument)
    end
  end

  describe 'sti_name' do
    it 'returns demodulized class name for TextInput' do
      expect(MarketAttributeResponse::TextInput.sti_name).to eq('TextInput')
    end

    it 'returns demodulized class name for FileUpload' do
      expect(MarketAttributeResponse::FileUpload.sti_name).to eq('FileUpload')
    end
  end

  describe 'source enum' do
    let(:response) { build(:market_attribute_response_text_input) }

    it 'has manual as default value' do
      expect(response.source).to eq('manual')
    end

    it 'can be set to auto' do
      response.source = :auto
      expect(response).to be_auto
    end

    it 'can be set to manual_after_api_failure' do
      response.source = :manual_after_api_failure
      expect(response).to be_manual_after_api_failure
    end
  end

  describe '::FILE_ATTACHABLE_TYPES' do
    it 'includes all file-attachable types' do
      expect(MarketAttributeResponse::FILE_ATTACHABLE_TYPES).to contain_exactly(
        'FileUpload',
        'InlineFileUpload',
        'CheckboxWithDocument',
        'RadioWithFileAndText',
        'FileOrTextarea',
        'PresentationIntervenants',
        'RealisationsLivraisons',
        'CapacitesTechniquesProfessionnellesOutillageEchantillons'
      )
    end

    it 'is frozen' do
      expect(MarketAttributeResponse::FILE_ATTACHABLE_TYPES).to be_frozen
    end
  end

  describe '#hidden?' do
    it 'returns true when hidden is true' do
      response = build(:market_attribute_response, hidden: true)
      expect(response.hidden?).to be true
    end

    it 'returns false when hidden is false' do
      response = build(:market_attribute_response, hidden: false)
      expect(response.hidden?).to be false
    end

    it 'returns false when hidden is nil' do
      response = build(:market_attribute_response, hidden: nil)
      expect(response.hidden?).to be false
    end
  end

  describe '.with_file_attachments' do
    it 'generates correct SQL query' do
      scope = MarketAttributeResponse.with_file_attachments
      expect(scope.to_sql).to include(
        "WHERE \"market_attribute_responses\".\"type\" IN ('FileUpload', 'InlineFileUpload', 'CheckboxWithDocument', 'RadioWithFileAndText', 'FileOrTextarea', 'PresentationIntervenants', 'RealisationsLivraisons', 'CapacitesTechniquesProfessionnellesOutillageEchantillons')"
      )
    end

    it 'can be chained with other scopes' do
      market_application = create(:market_application)
      scope = market_application.market_attribute_responses.with_file_attachments
      expect(scope).to be_a(ActiveRecord::Relation)
    end
  end

  describe '#form_field?' do
    forbidden_keys = %w[id type source hidden market_application_id market_attribute_id value
                        documents_blob_ids documents_attachment_ids documents_attachments_attributes _destroy]

    {
      market_attribute_response_text_input: %w[text],
      market_attribute_response_textarea: %w[text],
      market_attribute_response_email_input: %w[text],
      market_attribute_response_phone_input: %w[text],
      market_attribute_response_inline_url_input: %w[text],
      market_attribute_response_file_upload: %w[files],
      market_attribute_response_inline_file_upload: %w[files],
      market_attribute_response_file_or_textarea: %w[text files],
      market_attribute_response_checkbox_with_document: %w[checked files],
      market_attribute_response_radio_with_file_and_text: %w[radio_choice text files],
      market_attribute_response_chiffre_affaires: %w[year_1_turnover year_2_market_percentage year_3_fiscal_year_end],
      market_attribute_response_effectifs_moyens_annuels: %w[year_1_year year_2_average_staff year_3_management_staff],
      market_attribute_response_presentation_intervenants: %w[person_1700000000_nom person_1700000000_prenoms
                                                              person_1700000000_titres person_1700000000_cv_attachment_id
                                                              person_1700000000__destroy],
      market_attribute_response_realisations_livraisons: %w[realisation_17_resume realisation_17_date_debut
                                                            realisation_17_date_fin realisation_17_montant
                                                            realisation_17_description
                                                            realisation_17_attestation_bonne_execution
                                                            realisation_17__destroy],
      market_attribute_response_outillage_echantillons: %w[echantillon_17_description echantillon_17_fichiers
                                                           echantillon_17__destroy]
    }.each do |factory, accepted_keys|
      context "with #{factory}" do
        let(:response) { build(factory) }

        it 'accepts the value fields of its form' do
          expect(accepted_keys).to all(satisfy { |key| response.form_field?(key) })
        end

        it 'refuses technical and association fields' do
          expect(forbidden_keys).to all(satisfy { |key| !response.form_field?(key) })
        end

        it 'refuses value fields owned by other response types' do
          expect(response.form_field?('year_1_turnover_x')).to be false
          expect(response.form_field?('item_1_nom')).to be false
        end

        it 'refuses every field once filled by an API', unless: factory == :market_attribute_response_chiffre_affaires do
          response.source = :auto

          expect(accepted_keys).to all(satisfy { |key| !response.form_field?(key) })
        end
      end
    end

    context 'with a turnover response filled by an API' do
      let(:response) { build(:market_attribute_response_chiffre_affaires, source: :auto) }

      it 'keeps accepting the yearly fields, the API cells being protected by their setters' do
        expect(response.form_field?('year_1_market_percentage')).to be true
      end
    end

    context 'with an exclusion motif detected by BODACC' do
      let(:bodacc_attribute) { build(:market_attribute, :radio_with_file_and_text, api_name: 'bodacc') }
      let(:response) do
        build(:market_attribute_response_radio_with_file_and_text, market_attribute: bodacc_attribute, source: :auto,
          hidden: true, value: { 'radio_choice' => 'yes' })
      end

      it 'accepts the contestation text and documents' do
        expect(%w[text files]).to all(satisfy { |key| response.form_field?(key) })
      end

      it 'keeps the detected answer out of reach' do
        expect(response.form_field?('radio_choice')).to be false
      end

      it 'refuses the contestation fields on an answer filled by another API' do
        response.market_attribute = build(:market_attribute, :radio_with_file_and_text, api_name: 'ess')

        expect(response.form_field?('text')).to be false
      end
    end

    context 'with a repeatable response' do
      let(:response) { build(:market_attribute_response_presentation_intervenants) }

      it 'refuses an unknown item field' do
        expect(response.form_field?('person_17_admin')).to be false
      end

      it 'refuses an item key without a numeric index' do
        expect(response.form_field?('person_x_nom')).to be false
      end
    end
  end
end
