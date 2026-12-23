# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ApplicationHelper, type: :helper do
  describe '#snowfall_enabled?' do
    def on_environment(name)
      allow(Rails).to receive(:env).and_return(ActiveSupport::EnvironmentInquirer.new(name))
    end

    %w[sandbox staging].each do |environment|
      context "on #{environment}" do
        before { on_environment(environment) }

        it 'is enabled from the first of December' do
          travel_to(Date.new(2026, 12, 1)) { expect(helper.snowfall_enabled?).to be(true) }
        end

        it 'is enabled until the tenth of January' do
          travel_to(Date.new(2027, 1, 10)) { expect(helper.snowfall_enabled?).to be(true) }
        end

        it 'is enabled again the following winter' do
          travel_to(Date.new(2027, 12, 24)) { expect(helper.snowfall_enabled?).to be(true) }
        end

        it 'is disabled on the thirtieth of November' do
          travel_to(Date.new(2026, 11, 30)) { expect(helper.snowfall_enabled?).to be(false) }
        end

        it 'is disabled from the eleventh of January' do
          travel_to(Date.new(2027, 1, 11)) { expect(helper.snowfall_enabled?).to be(false) }
        end
      end
    end

    %w[development preprod production].each do |environment|
      it "is disabled on #{environment} during the holidays" do
        on_environment(environment)

        travel_to(Date.new(2026, 12, 24)) { expect(helper.snowfall_enabled?).to be(false) }
      end
    end
  end

  describe '#page_break_class' do
    it 'returns page-break-before for pdf context when index is positive' do
      expect(helper.page_break_class(:pdf, 1)).to eq('page-break-before')
    end

    it 'returns page-break-before for buyer context when index is positive' do
      expect(helper.page_break_class(:buyer, 2)).to eq('page-break-before')
    end

    it 'returns nil for web context' do
      expect(helper.page_break_class(:web, 1)).to be_nil
    end

    it 'returns nil when index is zero' do
      expect(helper.page_break_class(:pdf, 0)).to be_nil
    end
  end

  describe '#collapsible_toggle_button' do
    it 'renders a button with the collapsible-list controller attributes' do
      result = helper.collapsible_toggle_button
      expect(result).to have_css('button.collapsible-list__toggle', visible: :all)
      expect(result).to have_css('[data-collapsible-list-target="toggle"]', visible: :all)
      expect(result).to have_css('[data-action="collapsible-list#toggle"]', visible: :all)
    end

    it 'wraps the button in a centered div by default' do
      result = helper.collapsible_toggle_button
      expect(result).to have_css('div.collapsible-list__toggle-wrapper')
      expect(result).not_to include('collapsible-list__toggle-wrapper--left')
    end

    it 'aligns left when align: :left is passed' do
      result = helper.collapsible_toggle_button(align: :left)
      expect(result).to have_css('div.collapsible-list__toggle-wrapper--left')
    end
  end
end
