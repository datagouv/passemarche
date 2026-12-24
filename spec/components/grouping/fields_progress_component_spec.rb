# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Grouping::FieldsProgressComponent, type: :component do
  let(:public_market) { create(:public_market, :completed) }
  let(:market_application) { create(:market_application, public_market:) }
  let(:identity_attribute) do
    create(:market_attribute, key: 'company_name', category_key: 'identite_entreprise',
      subcategory_key: 'identification', public_markets: [public_market])
  end

  before do
    allow(SiretValidator).to receive(:valid?).and_return(true)
    identity_attribute
    create(:market_attribute, key: 'exclusion_question', category_key: 'exclusion_criteria',
      subcategory_key: 'exclusion_criteria', public_markets: [public_market])
  end

  it 'counts the completed fields out of the visible ones' do
    MarketAttributeResponse::TextInput.create!(market_application:, market_attribute: identity_attribute,
      value: { text: 'ACME Corp' })

    render_inline(described_class.new(market_application: market_application.reload))

    expect(page).to have_css('p', text: '1/2 champs complétés')
  end

  it 'shows zero when nothing has been filled yet' do
    render_inline(described_class.new(market_application:))

    expect(page).to have_css('p', text: '0/2 champs complétés')
  end
end
