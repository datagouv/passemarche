# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'shared/_snowfall', type: :view do
  context 'when snowfall is enabled' do
    before { allow(view).to receive(:snowfall_enabled?).and_return(true) }

    it 'renders decorative snowflakes hidden from assistive technologies' do
      render partial: 'shared/snowfall'

      expect(rendered).to have_css('.snowfall[aria-hidden="true"][data-controller="snowfall"]')
      expect(rendered).to have_css('.snowfall .snowfall__flake', count: 16)
    end
  end

  context 'when snowfall is disabled' do
    before { allow(view).to receive(:snowfall_enabled?).and_return(false) }

    it 'renders nothing' do
      render partial: 'shared/snowfall'

      expect(rendered.strip).to be_empty
    end
  end
end
