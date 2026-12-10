# frozen_string_literal: true

require 'rails_helper'

RSpec.describe SubmitGrouping, type: :organizer do
  let(:editor) { create(:editor) }
  let(:public_market) { create(:public_market, :completed, editor:) }
  let(:grouping) { create(:grouping, public_market:) }

  before do
    allow(SiretValidator).to receive(:valid?).and_return(true)
    grouping.mandataire_grouping_member.update!(status: :completed)
    create(:grouping_member, :co_traitant, grouping:, status: :completed, invitation_token_created_at: Time.current)
  end

  describe '.call' do
    subject(:result) { described_class.call(grouping:, submission_mode: :full) }

    it 'succeeds' do
      expect(result).to be_success
    end

    it 'submits the grouping' do
      expect { result }.to change { grouping.reload.submitted? }.from(false).to(true)
    end

    it 'queues the submission webhook' do
      expect { result }.to have_enqueued_job(GroupingSubmissionWebhookJob).with(grouping.id)
    end

    it 'notifies each co-traitant by email' do
      co_traitant = grouping.grouping_members.co_traitant.sole

      expect { result }.to have_enqueued_mail(GroupingSubmissionMailer, :submitted).with(co_traitant)
    end

    context 'when the mandataire kept answers for a lot type it no longer declares' do
      let(:public_market) { create(:public_market, :completed, :multi_type, editor:) }
      let(:mandataire_application) { grouping.mandataire_market_application }

      before do
        works_attribute = create(:market_attribute, public_markets: [public_market],
          market_types: [MarketType.find_by!(code: 'works')])
        mandataire_application.lots = [public_market.lots.find_by!(name: 'Prestations SI')]
        MarketAttributeResponse.build_for_attribute(works_attribute, market_application: mandataire_application).save!
      end

      it 'purges them before queuing the submission webhook' do
        responses_when_queued = nil
        allow(GroupingSubmissionWebhookJob).to receive(:perform_later) do
          responses_when_queued = mandataire_application.market_attribute_responses.reload.to_a
        end

        result

        expect(responses_when_queued).to eq([])
      end
    end

    context 'when the grouping is not submittable for the given mode' do
      subject(:result) { described_class.call(grouping:, submission_mode: :partial) }

      it 'fails' do
        expect(result).to be_failure
      end

      it 'does not submit the grouping' do
        expect { result }.not_to(change { grouping.reload.submitted? })
      end
    end
  end
end
