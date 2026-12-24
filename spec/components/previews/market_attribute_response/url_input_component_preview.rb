# frozen_string_literal: true

# @label URL Input Component
# @logical_path market_attribute_response
class MarketAttributeResponse::UrlInputComponentPreview < Lookbook::Preview
  # @label Display - Web Manual
  def display_web_manual
    response = create_response(source: :manual, text: 'https://www.example.com')
    render MarketAttributeResponse::UrlInputComponent.new(market_attribute_response: response, context: :web)
  end

  # @label Display - PDF Empty
  def display_pdf_empty
    response = create_response(source: :manual, text: '')
    render MarketAttributeResponse::UrlInputComponent.new(market_attribute_response: response, context: :pdf)
  end

  # @label Summary - To Complete (Web)
  def summary_to_complete
    response = create_response(source: :manual, text: '')
    render MarketAttributeResponse::UrlInputComponent.new(market_attribute_response: response, to_complete: true)
  end

  private

  # rubocop:disable Metrics/AbcSize
  def create_response(source:, text:)
    market_attribute = MarketAttribute.find_or_initialize_by(key: 'preview_url_input_component') do |attr|
      attr.input_type = :url_input
      attr.category_key = 'identite_entreprise'
      attr.subcategory_key = 'informations_generales'
      attr.mandatory = true
    end
    market_attribute.save! unless market_attribute.persisted?

    market_application = MarketApplication.first_or_create!(
      identifier: 'preview-app',
      public_market_id: PublicMarket.first&.id || create_public_market.id,
      siret: '73282932000074',
      attests_no_exclusion_motifs: false
    )

    response = MarketAttributeResponse::UrlInput.find_or_initialize_by(
      market_application:,
      market_attribute:
    )
    response.source = source
    response.value = { 'text' => text }
    response.save! unless response.persisted?
    response
  end
  # rubocop:enable Metrics/AbcSize

  def create_public_market
    PublicMarket.create!(
      identifier: 'preview-market',
      editor_id: Editor.first&.id || create_editor.id,
      name: 'Marché de preview',
      deadline: 1.month.from_now,
      siret: '73282932000074',
      market_type_codes: [MarketType.find_or_create_by(code: 'works', deleted_at: nil).code],
      completed_at: Time.zone.now,
      sync_status: :sync_completed
    )
  end

  def create_editor
    Editor.create!(
      name: 'Preview Editor'
    )
  end
end
