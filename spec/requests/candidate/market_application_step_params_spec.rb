# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Candidate step form parameters', type: :request do
  let(:public_market) { create(:public_market, :completed) }
  let(:user) { create(:user) }
  let(:market_application) { create(:market_application, public_market:, user:, application_mode: :solo) }
  let(:other_application) { create(:market_application, public_market:) }
  let(:text_attribute) do
    create(:market_attribute, :text_input, category_key: 'contact', subcategory_key: 'contact', public_markets: [public_market])
  end
  let(:file_attribute) do
    create(:market_attribute, :file_upload, category_key: 'contact', subcategory_key: 'contact', public_markets: [public_market])
  end

  before do
    sign_in_as_candidate(user, market_application)
    get step_candidate_market_application_path(market_application.identifier, :market_information)
  end

  def submit_contact_step(entry)
    patch step_candidate_market_application_path(market_application.identifier, :contact), params: {
      market_application: { market_attribute_responses_attributes: { '0' => entry } }
    }
  end

  def own_response_for(market_attribute)
    market_application.market_attribute_responses.find_by(market_attribute:)
  end

  it 'saves the value of the field and ignores the technical fields sent with it' do
    submit_contact_step(
      market_attribute_id: text_attribute.id, type: 'TextInput', text: 'Saisie du candidat',
      source: 'auto', hidden: 'true', market_application_id: other_application.id
    )

    saved = own_response_for(text_attribute)
    expect(saved.text).to eq('Saisie du candidat')
    expect(saved).to be_manual
    expect(saved.hidden).to be false
    expect(other_application.market_attribute_responses).to be_empty
  end

  it 'derives the response type from the attribute' do
    submit_contact_step(market_attribute_id: text_attribute.id, type: 'FileUpload', text: 'x')

    expect(own_response_for(text_attribute)).to be_a(MarketAttributeResponse::TextInput)
  end

  it 'never links a file of another application' do
    foreign_response = create(:market_attribute_response_file_upload, market_application: other_application,
      market_attribute: file_attribute)
    foreign_response.documents.attach(io: StringIO.new('%PDF-1.4'), filename: 'kbis.pdf', content_type: 'application/pdf')
    foreign_blob = foreign_response.documents.first.blob

    submit_contact_step(
      market_attribute_id: file_attribute.id, type: 'FileUpload',
      documents_blob_ids: [foreign_blob.id], documents_attachment_ids: [foreign_response.documents.first.id]
    )

    expect(ActiveStorage::Attachment.where(blob: foreign_blob).pluck(:record_id)).to eq([foreign_response.id])
    expect(own_response_for(file_attribute)&.documents.to_a).to be_blank
  end

  it 'ignores an empty value sent in place of the responses' do
    text_attribute

    patch step_candidate_market_application_path(market_application.identifier, :contact), params: {
      market_application: { market_attribute_responses_attributes: '' }
    }

    expect(response).to have_http_status(:redirect)
  end

  it 'ignores an attribute that does not belong to the market' do
    foreign_attribute = create(:market_attribute, :text_input, category_key: 'contact', subcategory_key: 'contact')

    submit_contact_step(market_attribute_id: foreign_attribute.id, type: 'TextInput', text: 'x')

    expect(market_application.market_attribute_responses).to be_empty
  end

  it 'never moves an existing response to another attribute' do
    file_response = create(:market_attribute_response_file_upload, market_application:, market_attribute: file_attribute)

    submit_contact_step(id: file_response.id, market_attribute_id: text_attribute.id, type: 'TextInput', text: 'x')

    expect(file_response.reload.market_attribute).to eq(file_attribute)
    expect(own_response_for(text_attribute).text).to eq('x')
  end

  it 'keeps the value of a response filled by an API' do
    api_response = create(:market_attribute_response_text_input, market_application:, market_attribute: text_attribute,
      source: :auto, value: { 'text' => 'Valeur API' })

    submit_contact_step(id: api_response.id, market_attribute_id: text_attribute.id, type: 'TextInput', text: 'Falsifiée')

    expect(api_response.reload.text).to eq('Valeur API')
  end

  it 'saves the contestation of an exclusion motif detected by BODACC, never the detected answer' do
    text_attribute
    bodacc_attribute = create(:market_attribute, :radio_with_file_and_text, api_name: 'bodacc', api_key: 'liquidation',
      category_key: 'motifs_exclusion', subcategory_key: 'motifs_exclusion_fiscales_et_sociales',
      public_markets: [public_market])
    motif = create(:market_attribute_response_radio_with_file_and_text, market_application:,
      market_attribute: bodacc_attribute, source: :auto, hidden: true, value: { 'radio_choice' => 'yes' })

    submit_contact_step(id: motif.id, market_attribute_id: bodacc_attribute.id, type: 'RadioWithFileAndText',
      text: 'Plan de redressement adopté', radio_choice: 'no')

    expect(motif.reload.text).to eq('Plan de redressement adopté')
    expect(motif.radio_choice).to eq('yes')
  end
end
