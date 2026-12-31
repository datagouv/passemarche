# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Form of a response filled by an API', type: :component do
  let(:market_application) { create(:market_application) }
  let(:form) do
    ActionView::Helpers::FormBuilder.new(:market_application, market_application, vc_test_controller.view_context, {})
  end

  {
    MarketAttributeResponse::TextInputComponent => [:market_attribute_response_text_input, 'Raison sociale API'],
    MarketAttributeResponse::TextareaComponent => [:market_attribute_response_textarea, 'Activité API'],
    MarketAttributeResponse::EmailInputComponent => [:market_attribute_response_email_input, 'api@example.com'],
    MarketAttributeResponse::PhoneInputComponent => [:market_attribute_response_phone_input, '01 98 76 54 32'],
    MarketAttributeResponse::UrlInputComponent => [:market_attribute_response_url_input, 'https://api.example.com'],
    MarketAttributeResponse::InlineUrlInputComponent => [:market_attribute_response_inline_url_input, 'https://api.example.com']
  }.each do |component_class, (factory, api_value)|
    it "keeps the API value out of the form of #{component_class.name.demodulize}" do
      response = create(factory, market_application:, source: :auto, value: { 'text' => api_value })

      render_inline(component_class.new(market_attribute_response: response, form:))

      expect(page).to have_no_css("input[value='#{api_value}']", visible: :all)
      expect(page).to have_css("input[name$='[market_attribute_id]']", visible: :all)
    end
  end

  it 'keeps the API turnover out of the form of the yearly turnover' do
    response = create(:market_attribute_response_chiffre_affaires, market_application:, source: :auto, value: {
      'year_1' => { 'turnover' => 987_654, 'fiscal_year_end' => '2025-12-31' },
      '_api_fields' => { 'year_1' => %w[turnover fiscal_year_end] }
    })

    render_inline(MarketAttributeResponse::CapaciteEconomiqueFinanciereChiffreAffairesGlobalAnnuelComponent.new(
      market_attribute_response: response, form:
    ))

    expect(page).to have_no_css("input[value='987654']", visible: :all)
    expect(page).to have_no_css("input[value='2025-12-31']", visible: :all)
    expect(page).to have_css("input[name$='[year_1_market_percentage]']")
  end
end
