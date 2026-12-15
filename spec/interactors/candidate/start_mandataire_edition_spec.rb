# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Candidate::StartMandataireEdition, type: :interactor do
  let(:public_market) { create(:public_market, :completed) }
  let(:grouping) { create(:grouping, public_market:) }
  let(:grouping_member) { create(:grouping_member, :co_traitant, grouping:, siret: '13002526500013') }

  before { allow(SiretValidator).to receive(:valid?).and_return(true) }

  describe '.call' do
    context 'when the co_traitant never opened their invitation' do
      it 'prepares an application without attaching it to anybody' do
        result = described_class.call(grouping_member:)

        expect(result).to be_success
        expect(result.market_application.siret).to eq('13002526500013')
        expect(result.market_application.user).to be_nil
        expect(grouping_member.reload.market_application).to eq(result.market_application)
      end

      it 'leaves the co_traitant status untouched until the mandataire saves something' do
        described_class.call(grouping_member:)

        expect(grouping_member.reload).to be_status_invited
      end
    end

    context 'when the co_traitant already has an application' do
      it 'reuses it' do
        application = create(:market_application, public_market:, siret: '13002526500013', application_mode: :groupement)
        grouping_member.update!(market_application: application)

        result = described_class.call(grouping_member:)

        expect(result.market_application).to eq(application)
      end
    end

    context 'when the grouping is locked' do
      it 'refuses to start the edition' do
        grouping.update!(submitted_at: Time.current, submission_mode: :full)

        result = described_class.call(grouping_member:)

        expect(result).to be_failure
        expect(result.message).to eq(I18n.t('candidate.market_applications.grouping_locked_error'))
        expect(grouping_member.reload.market_application).to be_nil
      end
    end

    context 'when the member is the mandataire' do
      it 'refuses to start the edition' do
        result = described_class.call(grouping_member: grouping.mandataire_grouping_member)

        expect(result).to be_failure
      end
    end
  end
end
