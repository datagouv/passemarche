# frozen_string_literal: true

require 'rails_helper'

RSpec.describe SummarySubmissionHelper, type: :helper do
  describe '#submit_summary_button_key' do
    let(:public_market) { create(:public_market, :completed) }
    let(:siret) { '73282932000074' }

    it 'keeps the transmission label for a solo application outside any grouping' do
      solo_application = create(:market_application, public_market:, siret:, application_mode: :solo)

      expect(helper.submit_summary_button_key(solo_application)).to eq('button.submit_summary')
    end

    it 'asks the mandataire to confirm its application information' do
      mandataire_application = create(:market_application, public_market:, siret:, application_mode: :groupement)
      create(:grouping, public_market:, mandataire_market_application: mandataire_application)

      expect(helper.submit_summary_button_key(mandataire_application)).to eq('button.submit_summary_mandataire')
    end

    it 'transmits only these application information for a solo application alongside a grouping' do
      user = create(:user)
      mandataire_application = create(:market_application, public_market:, siret:, application_mode: :groupement, user:)
      create(:grouping, public_market:, mandataire_market_application: mandataire_application)
      solo_application = create(:market_application, public_market:, siret:, application_mode: :solo, user:)

      expect(helper.submit_summary_button_key(solo_application)).to eq('button.submit_summary_solo_with_grouping')
    end
  end
end
