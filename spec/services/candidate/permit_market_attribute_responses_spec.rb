# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Candidate::PermitMarketAttributeResponses do
  subject(:filtered) { described_class.call(market_application:, params: ActionController::Parameters.new(raw)) }

  let(:public_market) { create(:public_market, :completed) }
  let(:market_application) { create(:market_application, public_market:) }
  let(:text_attribute) { create(:market_attribute, :text_input, public_markets: [public_market]) }

  context 'with a new response' do
    let(:raw) { { '0' => { 'market_attribute_id' => text_attribute.id.to_s, 'type' => 'TextInput', 'text' => 'Bonjour' } } }

    it 'keeps the value field and sets the type from the attribute' do
      expect(filtered).to eq(
        '0' => { 'market_attribute_id' => text_attribute.id, 'type' => 'TextInput', 'text' => 'Bonjour' }
      )
    end
  end

  context 'with a forged type' do
    let(:raw) { { '0' => { 'market_attribute_id' => text_attribute.id.to_s, 'type' => 'FileUpload', 'text' => 'x' } } }

    it 'uses the type of the attribute' do
      expect(filtered['0']['type']).to eq('TextInput')
    end
  end

  context 'with an existing response' do
    let!(:response) { create(:market_attribute_response_text_input, market_application:, market_attribute: text_attribute) }
    let(:other_response) { create(:market_attribute_response_text_input, market_application:) }
    let(:raw) do
      { '0' => { 'id' => other_response.id.to_s, 'market_attribute_id' => text_attribute.id.to_s, 'text' => 'x' } }
    end

    it 'targets the response of the attribute, whatever id the client sent' do
      expect(filtered['0']).to eq('id' => response.id, 'market_attribute_id' => text_attribute.id, 'text' => 'x')
    end
  end

  context 'with technical and association fields' do
    let(:raw) do
      {
        '0' => {
          'market_attribute_id' => text_attribute.id.to_s,
          'text' => 'x',
          'source' => 'auto',
          'hidden' => 'true',
          'market_application_id' => create(:market_application).id.to_s,
          'value' => { 'text' => 'y' },
          'documents_blob_ids' => ['1'],
          'documents_attachment_ids' => ['1'],
          '_destroy' => '1'
        }
      }
    end

    it 'drops them' do
      expect(filtered['0'].keys).to contain_exactly('market_attribute_id', 'type', 'text')
    end
  end

  context 'with an attribute of another market' do
    let(:foreign_attribute) { create(:market_attribute, :text_input) }
    let(:raw) { { '0' => { 'market_attribute_id' => foreign_attribute.id.to_s, 'text' => 'x' } } }

    it 'drops the whole entry' do
      expect(filtered).to be_empty
    end
  end

  context 'without market_attribute_id' do
    let(:raw) { { '0' => { 'text' => 'x' } } }

    it 'drops the whole entry' do
      expect(filtered).to be_empty
    end
  end

  context 'with a response filled by an API' do
    before { create(:market_attribute_response_text_input, market_application:, market_attribute: text_attribute, source: :auto) }

    let(:raw) { { '0' => { 'market_attribute_id' => text_attribute.id.to_s, 'text' => 'falsifié' } } }

    it 'drops its value fields' do
      expect(filtered['0']).not_to have_key('text')
    end
  end

  context 'with a multiple file field' do
    let(:file_attribute) { create(:market_attribute, :file_upload, public_markets: [public_market]) }
    let(:raw) { { '0' => { 'market_attribute_id' => file_attribute.id.to_s, 'files' => %w[signed_a signed_b] } } }

    it 'keeps the list of files' do
      expect(filtered['0']['files']).to eq(%w[signed_a signed_b])
    end
  end

  context 'with a single file sent to a file field' do
    let(:file_attribute) { create(:market_attribute, :file_upload, public_markets: [public_market]) }
    let(:raw) { { '0' => { 'market_attribute_id' => file_attribute.id.to_s, 'files' => 'signed_a' } } }

    it 'keeps the file' do
      expect(filtered['0']['files']).to eq('signed_a')
    end
  end

  context 'with a nested hash in a scalar field' do
    let(:raw) { { '0' => { 'market_attribute_id' => text_attribute.id.to_s, 'text' => { 'evil' => 'x' } } } }

    it 'drops the field' do
      expect(filtered['0']).not_to have_key('text')
    end
  end

  context 'with a list sent for a single value field' do
    let(:raw) { { '0' => { 'market_attribute_id' => text_attribute.id.to_s, 'text' => %w[a b] } } }

    it 'drops the field' do
      expect(filtered['0']).not_to have_key('text')
    end
  end

  context 'with a repeatable response' do
    let(:people_attribute) { create(:market_attribute, :presentation_intervenants, public_markets: [public_market]) }
    let(:raw) do
      {
        '0' => {
          'market_attribute_id' => people_attribute.id.to_s,
          'person_17_nom' => 'Martin',
          'person_17_cv_attachment_id' => 'signed_cv',
          'person_17__destroy' => '0',
          'person_17_prenoms' => %w[Jean Paul],
          'person_17_admin' => 'true'
        }
      }
    end

    it 'keeps only the item fields of its schema' do
      expect(filtered['0'].except('market_attribute_id', 'type')).to eq(
        'person_17_nom' => 'Martin', 'person_17_cv_attachment_id' => 'signed_cv', 'person_17__destroy' => '0'
      )
    end
  end
end
