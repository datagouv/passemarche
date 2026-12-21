# frozen_string_literal: true

require 'rails_helper'

RSpec.describe MarketAttributeResponse::BaseComponent, type: :component do
  let(:market_attribute) { create(:market_attribute, :text_input, key: 'test_field') }

  describe '#form_mode?' do
    context 'with form builder' do
      it 'returns true' do
        response = create(:market_attribute_response_text_input, market_attribute:, value: { 'text' => 'Test' })
        form = double('FormBuilder')
        component = described_class.new(market_attribute_response: response, form:)

        expect(component.form_mode?).to be true
      end
    end

    context 'without form builder' do
      it 'returns false' do
        response = create(:market_attribute_response_text_input, market_attribute:, value: { 'text' => 'Test' })
        component = described_class.new(market_attribute_response: response)

        expect(component.form_mode?).to be false
      end
    end
  end

  describe '#display_mode?' do
    context 'with form builder' do
      it 'returns false' do
        response = create(:market_attribute_response_text_input, market_attribute:, value: { 'text' => 'Test' })
        form = double('FormBuilder')
        component = described_class.new(market_attribute_response: response, form:)

        expect(component.display_mode?).to be false
      end
    end

    context 'without form builder' do
      it 'returns true' do
        response = create(:market_attribute_response_text_input, market_attribute:, value: { 'text' => 'Test' })
        component = described_class.new(market_attribute_response: response)

        expect(component.display_mode?).to be true
      end
    end
  end

  describe '#manual?' do
    context 'with manual source' do
      it 'returns true' do
        response = create(:market_attribute_response_text_input, market_attribute:, source: :manual, value: { 'text' => 'Test' })
        component = described_class.new(market_attribute_response: response)

        expect(component.manual?).to be true
      end
    end

    context 'with manual_after_api_failure source' do
      it 'returns true' do
        response = create(:market_attribute_response_text_input, market_attribute:, source: :manual_after_api_failure, value: { 'text' => 'Test' })
        component = described_class.new(market_attribute_response: response)

        expect(component.manual?).to be true
      end
    end

    context 'with auto source' do
      it 'returns false' do
        response = create(:market_attribute_response_text_input, market_attribute:, source: :auto, value: { 'text' => 'Auto' })
        component = described_class.new(market_attribute_response: response)

        expect(component.manual?).to be false
      end
    end
  end

  describe '#auto?' do
    context 'with auto source' do
      it 'returns true' do
        response = create(:market_attribute_response_text_input, market_attribute:, source: :auto, value: { 'text' => 'Auto' })
        component = described_class.new(market_attribute_response: response)

        expect(component.auto?).to be true
      end
    end

    context 'with manual source' do
      it 'returns false' do
        response = create(:market_attribute_response_text_input, market_attribute:, source: :manual, value: { 'text' => 'Test' })
        component = described_class.new(market_attribute_response: response)

        expect(component.auto?).to be false
      end
    end
  end

  describe '#manual_after_api_failure?' do
    context 'with manual_after_api_failure source' do
      it 'returns true' do
        response = create(:market_attribute_response_text_input, market_attribute:, source: :manual_after_api_failure, value: { 'text' => 'Test' })
        component = described_class.new(market_attribute_response: response)

        expect(component.manual_after_api_failure?).to be true
      end
    end

    context 'with manual source' do
      it 'returns false' do
        response = create(:market_attribute_response_text_input, market_attribute:, source: :manual, value: { 'text' => 'Test' })
        component = described_class.new(market_attribute_response: response)

        expect(component.manual_after_api_failure?).to be false
      end
    end
  end

  describe '#show_value?' do
    context 'with manual source' do
      it 'returns true regardless of context' do
        response = create(:market_attribute_response_text_input, market_attribute:, source: :manual, value: { 'text' => 'Test' })
        component_web = described_class.new(market_attribute_response: response, context: :web)
        component_buyer = described_class.new(market_attribute_response: response, context: :buyer)

        expect(component_web.show_value?).to be true
        expect(component_buyer.show_value?).to be true
      end
    end

    context 'with auto source and web context' do
      it 'returns false' do
        response = create(:market_attribute_response_text_input, market_attribute:, source: :auto, value: { 'text' => 'Auto' })
        component = described_class.new(market_attribute_response: response, context: :web)

        expect(component.show_value?).to be false
      end
    end

    context 'with auto source and pdf context' do
      it 'returns false' do
        response = create(:market_attribute_response_text_input, market_attribute:, source: :auto, value: { 'text' => 'Auto' })
        component = described_class.new(market_attribute_response: response, context: :pdf)

        expect(component.show_value?).to be false
      end
    end

    context 'with auto source and buyer context' do
      it 'returns true' do
        response = create(:market_attribute_response_text_input, market_attribute:, source: :auto, value: { 'text' => 'Auto' })
        component = described_class.new(market_attribute_response: response, context: :buyer)

        expect(component.show_value?).to be true
      end
    end
  end

  describe '#field_label' do
    it 'returns DB value when candidate_name is present' do
      market_attribute.update!(candidate_name: 'DB Label')
      response = create(:market_attribute_response_text_input, market_attribute:, value: { 'text' => 'Test' })
      component = described_class.new(market_attribute_response: response)

      expect(component.field_label).to eq('DB Label')
    end

    it 'falls back to humanized key when candidate_name is blank' do
      response = create(:market_attribute_response_text_input, market_attribute:, value: { 'text' => 'Test' })
      component = described_class.new(market_attribute_response: response)

      expect(component.field_label).to eq('Test field')
    end
  end

  describe '#field_description' do
    it 'returns DB value when candidate_description is present' do
      market_attribute.update!(candidate_description: 'DB Description')
      response = create(:market_attribute_response_text_input, market_attribute:, value: { 'text' => 'Test' })
      component = described_class.new(market_attribute_response: response)

      expect(component.field_description).to eq('DB Description')
    end

    it 'returns nil when candidate_description is blank' do
      response = create(:market_attribute_response_text_input, market_attribute:, value: { 'text' => 'Test' })
      component = described_class.new(market_attribute_response: response)

      expect(component.field_description).to be_nil
    end
  end

  describe '#market_attribute' do
    it 'returns the market attribute from the response' do
      response = create(:market_attribute_response_text_input, market_attribute:, value: { 'text' => 'Test' })
      component = described_class.new(market_attribute_response: response)

      expect(component.market_attribute).to eq(market_attribute)
    end
  end

  describe '#auto_filled_message' do
    it 'returns i18n translation' do
      response = create(:market_attribute_response_text_input, market_attribute:, value: { 'text' => 'Test' })
      component = described_class.new(market_attribute_response: response)

      allow(I18n).to receive(:t).with('candidate.market_applications.auto_filled_message')
        .and_return('Automatically filled')

      expect(component.auto_filled_message).to eq('Automatically filled')
    end
  end

  describe '#empty_field_message, libellé « À renseigner » de la synthèse' do
    empty_responses = {
      MarketAttributeResponse::TextInputComponent => :market_attribute_response_text_input,
      MarketAttributeResponse::EmailInputComponent => :market_attribute_response_email_input,
      MarketAttributeResponse::PhoneInputComponent => :market_attribute_response_phone_input,
      MarketAttributeResponse::UrlInputComponent => :market_attribute_response_url_input,
      MarketAttributeResponse::InlineUrlInputComponent => :market_attribute_response_inline_url_input,
      MarketAttributeResponse::TextareaComponent => :market_attribute_response_textarea,
      MarketAttributeResponse::RadioWithFileAndTextComponent => :market_attribute_response_radio_with_file_and_text,
      MarketAttributeResponse::FileOrTextareaComponent => :market_attribute_response_file_or_textarea,
      MarketAttributeResponse::FileUploadComponent => :market_attribute_response_file_upload,
      MarketAttributeResponse::InlineFileUploadComponent => :market_attribute_response_inline_file_upload,
      MarketAttributeResponse::CapaciteEconomiqueFinanciereChiffreAffairesGlobalAnnuelComponent =>
        :market_attribute_response_chiffre_affaires,
      MarketAttributeResponse::CapaciteEconomiqueFinanciereEffectifsMoyensAnnuelsComponent =>
        :market_attribute_response_effectifs_moyens_annuels,
      MarketAttributeResponse::CapacitesTechniquesProfessionnellesOutillageEchantillonsComponent =>
        :market_attribute_response_outillage_echantillons,
      MarketAttributeResponse::PresentationIntervenantsComponent =>
        :market_attribute_response_presentation_intervenants,
      MarketAttributeResponse::RealisationsLivraisonsComponent =>
        :market_attribute_response_realisations_livraisons
    }

    replaced_messages = [
      'Non renseigné',
      'Certificat non renseigné',
      'Aucune description ni fichier fourni',
      'Aucun fichier téléchargé',
      'Aucun échantillon renseigné',
      'Aucune réalisation renseignée',
      'Aucune personne renseignée'
    ]

    empty_responses.each do |component_class, factory|
      describe component_class do
        let(:response) { create(factory, source: :manual, value: {}) }

        it 'affiche « À renseigner » sur la synthèse avant transmission' do
          render_inline(component_class.new(market_attribute_response: response, to_complete: true))

          expect(page).to have_text('À renseigner')
          replaced_messages.each { |message| expect(page).to have_no_text(message) }
        end

        without_cross = [MarketAttributeResponse::RadioWithFileAndTextComponent, MarketAttributeResponse::PhoneInputComponent]
        unless without_cross.include?(component_class)
          it 'précède « À renseigner » de la croix rouge' do
            render_inline(component_class.new(market_attribute_response: response, to_complete: true))

            expect(page).to have_css('svg.fr-alert__icon')
          end
        end

        it 'garde le libellé historique ailleurs' do
          render_inline(component_class.new(market_attribute_response: response, context: :pdf))

          expect(page).to have_no_text('À renseigner')
        end
      end
    end

    describe MarketAttributeResponse::FileOrTextareaComponent do
      it 'garde « Aucun fichier téléchargé » quand une description est fournie' do
        response = create(:market_attribute_response_file_or_textarea, source: :manual, value: { 'text' => 'Ma description' })

        render_inline(described_class.new(market_attribute_response: response, to_complete: true))

        expect(page).to have_text('Aucun fichier téléchargé')
        expect(page).to have_no_text('À renseigner')
      end
    end

    describe MarketAttributeResponse::CheckboxWithDocumentComponent do
      let(:response) { create(:market_attribute_response_checkbox_with_document, source: :manual, value: { 'checked' => false }) }

      it 'affiche « À renseigner » pour une case non cochée sur la synthèse avant transmission' do
        render_inline(described_class.new(market_attribute_response: response, to_complete: true))

        expect(page).to have_text('À renseigner')
        expect(page).to have_no_text('Non certifié')
      end

      it 'garde « Non certifié » ailleurs' do
        render_inline(described_class.new(market_attribute_response: response, context: :pdf))

        expect(page).to have_text('Non certifié')
      end
    end

    describe MarketAttributeResponse::InlineFileUploadComponent do
      it 'garde « Non renseigné » pour un champ récupéré automatiquement sans document' do
        response = create(:market_attribute_response_inline_file_upload, source: :auto, value: {})

        render_inline(described_class.new(market_attribute_response: response, to_complete: true))

        expect(page).to have_text('Non renseigné')
      end
    end

    describe MarketAttributeResponse::PhoneInputComponent do
      it 'affiche « À renseigner » sans croix rouge pour le téléphone' do
        response = create(:market_attribute_response_phone_input, source: :manual, value: {})

        render_inline(described_class.new(market_attribute_response: response, to_complete: true))

        expect(page).to have_text('À renseigner')
        expect(page).to have_no_css('svg.fr-alert__icon')
      end
    end

    describe MarketAttributeResponse::RadioWithFileAndTextComponent do
      it 'garde le badge « À renseigner » sans croix rouge, le badge signalant déjà le manque' do
        response = create(:market_attribute_response_radio_with_file_and_text, source: :manual, value: {})

        render_inline(described_class.new(market_attribute_response: response, to_complete: true))

        expect(page).to have_css('.fr-badge', text: 'À renseigner')
        expect(page).to have_no_css('.fr-badge svg')
      end

      it 'garde « Aucune information complémentaire fournie » quand la question a une réponse' do
        response = create(:market_attribute_response_radio_with_file_and_text, source: :manual, value: { 'radio_choice' => 'yes' })

        render_inline(described_class.new(market_attribute_response: response, to_complete: true))

        expect(page).to have_no_text('À renseigner')
      end
    end
  end
end
