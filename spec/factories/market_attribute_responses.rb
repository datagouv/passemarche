# frozen_string_literal: true

FactoryBot.define do
  factory :market_attribute_response do
    association :market_application
    association :market_attribute, :text_input
    value { nil }

    factory :market_attribute_response_checkbox_with_document, class: 'MarketAttributeResponse::CheckboxWithDocument' do
      association :market_attribute, :checkbox_with_document
    end

    factory :market_attribute_response_textarea, class: 'MarketAttributeResponse::Textarea' do
      association :market_attribute, :textarea
    end

    factory :market_attribute_response_text_input, class: 'MarketAttributeResponse::TextInput' do
      association :market_attribute, :text_input
    end

    factory :market_attribute_response_file_upload, class: 'MarketAttributeResponse::FileUpload' do
      association :market_attribute, :file_upload
    end

    factory :market_attribute_response_file_or_textarea, class: 'MarketAttributeResponse::FileOrTextarea' do
      type { 'FileOrTextarea' }
      association :market_attribute, :file_or_textarea
    end

    factory :market_attribute_response_phone_input, class: 'MarketAttributeResponse::PhoneInput' do
      association :market_attribute, :phone
    end

    factory :market_attribute_response_email_input, class: 'MarketAttributeResponse::EmailInput' do
      association :market_attribute, :email
    end

    factory :market_attribute_response_inline_file_upload, class: 'MarketAttributeResponse::InlineFileUpload' do
      association :market_attribute, :inline_file_upload
    end

    factory :market_attribute_response_inline_url_input, class: 'MarketAttributeResponse::InlineUrlInput' do
      association :market_attribute, :inline_url_input
    end

    factory :market_attribute_response_url_input, class: 'MarketAttributeResponse::UrlInput' do
      association :market_attribute, :url_input
    end

    factory :market_attribute_response_radio_with_file_and_text, class: 'MarketAttributeResponse::RadioWithFileAndText' do
      association :market_attribute, :radio_with_file_and_text
    end

    factory :market_attribute_response_chiffre_affaires,
      class: 'MarketAttributeResponse::CapaciteEconomiqueFinanciereChiffreAffairesGlobalAnnuel' do
      association :market_attribute, :chiffre_affaires
    end

    factory :market_attribute_response_effectifs_moyens_annuels,
      class: 'MarketAttributeResponse::CapaciteEconomiqueFinanciereEffectifsMoyensAnnuels' do
      association :market_attribute, :effectifs_moyens_annuels
    end

    factory :market_attribute_response_outillage_echantillons,
      class: 'MarketAttributeResponse::CapacitesTechniquesProfessionnellesOutillageEchantillons' do
      association :market_attribute, :outillage_echantillons
    end

    factory :market_attribute_response_presentation_intervenants,
      class: 'MarketAttributeResponse::PresentationIntervenants' do
      association :market_attribute, :presentation_intervenants
    end

    factory :market_attribute_response_realisations_livraisons,
      class: 'MarketAttributeResponse::RealisationsLivraisons' do
      association :market_attribute, :realisations_livraisons
    end
  end
end
