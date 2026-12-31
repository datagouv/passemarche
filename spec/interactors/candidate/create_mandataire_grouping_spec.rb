# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Candidate::CreateMandataireGrouping, type: :interactor do
  let(:editor) { create(:editor) }
  let(:public_market) { create(:public_market, :completed, editor:) }
  let(:siret) { '73282932000074' }
  let(:user) { create(:user) }
  let(:market_application) { create(:market_application, public_market:, siret:, user:, application_mode: :groupement) }

  before { allow(SiretValidator).to receive(:valid?).and_return(true) }

  describe '.call' do
    it 'creates a grouping with the application as mandataire' do
      result = described_class.call(market_application:)

      expect(result).to be_success
      expect(result.grouping.mandataire_market_application).to eq(market_application)
      expect(result.grouping.public_market).to eq(public_market)
    end

    it 'creates the mandataire member to prepare, with the candidate email' do
      member = described_class.call(market_application:).grouping.mandataire_grouping_member

      expect(member).to be_status_to_prepare
      expect(member.siret).to eq(siret)
      expect(member.email).to eq(user.email)
    end

    it 'does not record the grouping as mixte by default' do
      expect(described_class.call(market_application:).grouping).not_to be_mixte
    end

    it 'records the grouping as mixte when asked' do
      expect(described_class.call(market_application:, mixte: true).grouping).to be_mixte
    end

    context 'when the SIRET is already mandataire of a grouping on this market' do
      before do
        other_application = create(:market_application, public_market:, siret:, application_mode: :groupement)
        create(:grouping, public_market:, mandataire_market_application: other_application)
      end

      it 'fails with the already mandataire error' do
        result = described_class.call(market_application:)

        expect(result).to be_failure
        expect(result.errors[:application_mode]).to include(I18n.t('candidate.validations.already_mandataire'))
      end

      it 'does not leave an empty grouping behind' do
        expect { described_class.call(market_application:) }.not_to change(Grouping, :count)
      end
    end
  end
end
