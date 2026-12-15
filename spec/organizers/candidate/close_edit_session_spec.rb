# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Candidate::CloseEditSession, type: :interactor do
  let(:public_market) { create(:public_market, :completed) }
  let(:grouping) { create(:grouping, public_market:) }
  let(:market_application) do
    create(:market_application, public_market:, siret: '13002526500013', application_mode: :groupement)
  end
  let!(:member) do
    create(:grouping_member, :co_traitant, grouping:, siret: '13002526500013', market_application:, status: :completed)
  end

  before { allow(SiretValidator).to receive(:valid?).and_return(true) }

  describe '.call' do
    context 'when the mandataire edited the transmitted form of the co_traitant' do
      before { member.update!(mandataire_edited_at: Time.current) }

      it 'notifies the co_traitant' do
        expect { described_class.call(market_application:) }.to have_enqueued_mail(GroupingFormEditedMailer, :edited)
      end

      it 'notifies only once for the same edits' do
        described_class.call(market_application:)

        expect { described_class.call(market_application:) }.not_to have_enqueued_mail(GroupingFormEditedMailer)
        expect(member.reload.mandataire_edited_at).to be_nil
      end
    end

    context 'when nobody but the co_traitant edited the form' do
      it 'does not notify anybody' do
        expect { described_class.call(market_application:) }.not_to have_enqueued_mail(GroupingFormEditedMailer)
      end
    end

    context 'when the application is a solo application' do
      it 'succeeds without notifying anybody' do
        solo_application = create(:market_application, public_market:, siret: '35600000000048')

        result = described_class.call(market_application: solo_application)

        expect(result).to be_success
        expect { result }.not_to have_enqueued_mail(GroupingFormEditedMailer)
      end
    end
  end
end
