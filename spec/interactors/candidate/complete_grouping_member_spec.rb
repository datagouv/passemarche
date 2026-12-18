# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Candidate::CompleteGroupingMember, type: :interactor do
  let(:editor) { create(:editor) }
  let(:public_market) { create(:public_market, :completed, editor:) }

  before do
    allow(SiretValidator).to receive(:valid?).and_return(true)
  end

  describe '.call' do
    subject(:result) { described_class.call(market_application:, access:) }

    let(:access) { build(:market_application_access) }

    context 'when the application belongs to a grouping member and is not completed yet' do
      let(:grouping) { create(:grouping, public_market:) }
      let(:market_application) { grouping.mandataire_market_application }

      it 'succeeds' do
        expect(result).to be_success
      end

      it 'marks the market_application as completed' do
        expect { result }.to change { market_application.reload.completed? }.from(false).to(true)
      end

      it 'marks the grouping_member as completed' do
        expect { result }.to change { grouping.mandataire_grouping_member.reload.status_completed? }.from(false).to(true)
      end

      it 'does not generate any attestation, PDF or webhook' do
        expect(GenerateAttestationPdf).not_to receive(:call)
        expect(QueueMarketApplicationWebhook).not_to receive(:call)

        result
      end
    end

    context 'when the application belongs to a co_traitant' do
      let(:grouping) { create(:grouping, public_market:) }
      let(:market_application) do
        create(:market_application, public_market:, siret: '80245139600021', application_mode: :groupement)
      end

      before do
        grouping.mandataire_market_application.update!(user: create(:user))
        create(:grouping_member, :co_traitant, grouping:, siret: market_application.siret, market_application:)
      end

      it 'notifies the mandataire' do
        expect { result }.to have_enqueued_mail(GroupingMemberCompletionMailer, :completed)
      end

      it 'does not tell the co_traitant that the mandataire completed the form they transmitted themselves' do
        expect { result }.not_to have_enqueued_mail(GroupingFormEditedMailer, :transmitted)
      end

      context 'when the mandataire removed its only lot on a market with lots' do
        before do
          create(:lot, public_market:)
          grouping.update!(legal_type: :conjoint)
          market_application.complete!
          market_application.grouping_member.update!(status: :to_complete)
        end

        it 'refuses to transmit the application again without any lot' do
          expect(result).to be_failure
          expect(result.message).to eq(I18n.t('candidate.market_applications.lots_missing_error'))
          expect(market_application.grouping_member.reload).to be_status_to_complete
        end
      end

      context 'when the co_traitant transmits again after editing its application' do
        before do
          market_application.complete!
          market_application.grouping_member.mark_completed!
          market_application.grouping_member.mark_in_progress!
        end

        it 'marks the grouping_member as completed again' do
          expect { result }.to change { market_application.grouping_member.reload.status_completed? }.from(false).to(true)
        end

        it 'succeeds without changing the transmission date' do
          expect { result }.not_to(change { market_application.reload.completed_at })
          expect(result).to be_success
        end

        it 'notifies the mandataire of the modification' do
          expect { result }.to have_enqueued_mail(GroupingMemberCompletionMailer, :modified)
        end

        it 'does not send the mail of the mandataire edits on the transmission of the co_traitant' do
          market_application.grouping_member.update!(mandataire_edited_at: 1.hour.ago)

          expect { result }.not_to have_enqueued_mail(GroupingFormEditedMailer)
          expect(market_application.grouping_member.reload.mandataire_edited_at).to be_present
        end

        it 'refuses to transmit again an application that is no longer valid' do
          allow(market_application).to receive(:valid?).and_return(false)

          expect(result).to be_failure
          expect(market_application.grouping_member.reload).to be_status_in_progress
        end
      end
    end

    context 'when the mandataire transmits on behalf of a co_traitant' do
      let(:grouping) { create(:grouping, public_market:) }
      let(:market_application) do
        create(:market_application, public_market:, siret: '80245139600021', application_mode: :groupement)
      end
      let(:access) { build(:market_application_access, :delegated, market_application:) }
      let(:member) { market_application.grouping_member }

      before do
        grouping.mandataire_market_application.update!(user: create(:user))
        create(:grouping_member, :co_traitant, grouping:, siret: market_application.siret, market_application:)
      end

      it 'decides from the stored application rather than a stale copy, so that a second transmission sends no second mail' do
        stale_copy = MarketApplication.find(market_application.id)
        described_class.call(market_application:, access:)

        expect { described_class.call(market_application: stale_copy, access:) }
          .not_to have_enqueued_mail(GroupingFormEditedMailer, :transmitted)
      end

      it 'transmits the co_traitant application' do
        expect(result).to be_success
        expect(market_application.reload).to be_completed
        expect(member.reload).to be_status_completed
      end

      it 'does not notify the mandataire of their own transmission' do
        expect { result }.not_to have_enqueued_mail(GroupingMemberCompletionMailer)
      end

      it 'tells the co_traitant that the mandataire transmitted the form they never transmitted' do
        expect { result }.to have_enqueued_mail(GroupingFormEditedMailer, :transmitted).with(market_application.grouping_member)
      end

      it 'does not tell the co_traitant that their form was modified' do
        expect { result }.not_to have_enqueued_mail(GroupingFormEditedMailer, :edited)
      end

      context 'when the co_traitant had already transmitted the edited form' do
        before do
          market_application.complete!
          member.update!(status: :completed, mandataire_edited_at: Time.current)
        end

        it 'does not tell the co_traitant again that their form was transmitted' do
          expect { result }.not_to have_enqueued_mail(GroupingFormEditedMailer, :transmitted)
        end

        it 'notifies the co_traitant of the edits once' do
          expect { result }.to have_enqueued_mail(GroupingFormEditedMailer, :edited).once
          expect(member.reload.mandataire_edited_at).to be_nil
        end
      end
    end

    context 'when the application is not linked to any grouping member (solo)' do
      let(:market_application) { create(:market_application, public_market:, application_mode: :solo) }

      it 'succeeds and only marks the application as completed' do
        expect(result).to be_success
        expect(market_application.reload).to be_completed
      end
    end

    context 'when the mandataire transmits again after editing its application' do
      let(:grouping) { create(:grouping, public_market:) }
      let(:market_application) { grouping.mandataire_market_application }

      before do
        market_application.complete!
        grouping.mandataire_grouping_member.mark_in_progress!
      end

      it 'marks the grouping_member as completed again without changing the transmission date' do
        expect { result }.not_to(change { market_application.reload.completed_at })
        expect(result).to be_success
        expect(grouping.mandataire_grouping_member.reload).to be_status_completed
      end

      it 'does not send any notification' do
        expect { result }.not_to have_enqueued_mail(GroupingMemberCompletionMailer)
      end
    end

    context 'when the grouping has been submitted meanwhile' do
      let(:grouping) { create(:grouping, public_market:) }
      let(:market_application) do
        create(:market_application, public_market:, siret: '80245139600021', application_mode: :groupement)
      end

      before do
        grouping.mandataire_market_application.update!(user: create(:user))
        create(:grouping_member, :co_traitant, grouping:, siret: market_application.siret, market_application:)
        grouping.update!(submitted_at: Time.current, submission_mode: :partial)
      end

      it 'refuses the transmission' do
        expect(result).to be_failure
        expect(result.message).to eq(I18n.t('candidate.market_applications.grouping_locked_error'))
        expect(market_application.reload).not_to be_completed
        expect(market_application.grouping_member.reload).not_to be_status_completed
      end

      it 'does not notify the mandataire' do
        expect { result }.not_to have_enqueued_mail(GroupingMemberCompletionMailer)
      end
    end
  end
end
