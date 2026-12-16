# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Lookbook previews', type: :request do
  let(:preview_path) { '/lookbook/preview/market_attribute_response/text_input/form_manual' }

  it 'renders a preview that creates the records it needs' do
    get preview_path

    expect(response).to have_http_status(:ok)
  end

  it 'leaves no record in the database once the preview is rendered' do
    expect { get preview_path }
      .not_to change { [MarketAttribute.count, MarketApplication.count, PublicMarket.count, Editor.count] }
  end
end
