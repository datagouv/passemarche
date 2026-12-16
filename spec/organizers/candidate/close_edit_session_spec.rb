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
  let(:delegated_access) { build(:market_application_access, :delegated, market_application:) }
  let(:own_access) { build(:market_application_access, market_application:) }

  before { allow(SiretValidator).to receive(:valid?).and_return(true) }

  describe '.call' do
    context 'when the mandataire closes a session in which they changed the transmitted form' do
      before { member.update!(mandataire_edited_at: Time.current) }

      it 'notifies the co_traitant' do
        expect { described_class.call(market_application:, access: delegated_access) }
          .to have_enqueued_mail(GroupingFormEditedMailer, :edited)
      end

      it 'notifies only once for the same edits' do
        described_class.call(market_application:, access: delegated_access)

        expect { described_class.call(market_application:, access: delegated_access) }
          .not_to have_enqueued_mail(GroupingFormEditedMailer)
        expect(member.reload.mandataire_edited_at).to be_nil
      end
    end

    context 'when the mandataire closes a session in which they changed nothing' do
      it 'does not notify anybody' do
        expect { described_class.call(market_application:, access: delegated_access) }
          .not_to have_enqueued_mail(GroupingFormEditedMailer)
      end
    end

    context 'when the co_traitant closes their own session after edits of the mandataire' do
      before { member.update!(mandataire_edited_at: Time.current) }

      it 'does not tell the co_traitant about their own form' do
        expect { described_class.call(market_application:, access: own_access) }
          .not_to have_enqueued_mail(GroupingFormEditedMailer)
      end

      it 'keeps the pending mandataire edit for the notification to come' do
        described_class.call(market_application:, access: own_access)

        expect(member.reload.mandataire_edited_at).to be_present
      end
    end

    context 'when the session ends' do
      it 'frees the form for the others' do
        market_application.lock_edit!(delegated_access.user)

        described_class.call(market_application:, access: delegated_access)

        expect(market_application.reload.edit_locked_by_user).to be_nil
      end

      it 'leaves alone the lock somebody else took meanwhile' do
        other_user = create(:user)
        market_application.lock_edit!(other_user)

        described_class.call(market_application:, access: delegated_access)

        expect(market_application.reload.edit_locked_by_user).to eq(other_user)
      end
    end

    context 'when the application is a solo application' do
      it 'succeeds without notifying anybody' do
        solo_application = create(:market_application, public_market:, siret: '35600000000048')

        result = nil
        expect { result = described_class.call(market_application: solo_application, access: own_access) }
          .not_to have_enqueued_mail(GroupingFormEditedMailer)
        expect(result).to be_success
      end
    end
  end
end
