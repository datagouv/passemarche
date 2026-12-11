# frozen_string_literal: true

require 'rails_helper'

RSpec.describe ReopenGrouping, type: :organizer do
  before { allow(SiretValidator).to receive(:valid?).and_return(true) }

  let(:public_market) { create(:public_market, :completed) }
  let(:grouping) { create(:grouping, public_market:, submitted_at: 1.day.ago, submission_mode: :full, sync_status: :sync_completed) }
  let!(:invited_co_traitant) do
    create(:grouping_member, :co_traitant, grouping:, status: :transmitted, invitation_token_created_at: 2.days.ago)
  end

  it 'reopens the grouping without changing any status' do
    result = described_class.call(grouping:)

    expect(result).to be_success
    expect(grouping.reload).to be_reopened
    expect(invited_co_traitant.reload).to be_status_transmitted
  end

  it 'tells each invited co-traitant that its application can be edited again' do
    create(:grouping_member, :co_traitant, grouping:)

    expect { described_class.call(grouping:) }
      .to have_enqueued_mail(GroupingReopeningMailer, :reopened).with(invited_co_traitant).once
  end

  it 'refuses once the deadline has passed' do
    public_market.update_column(:deadline, 1.day.ago)

    result = described_class.call(grouping:)

    expect(result).to be_failure
    expect(grouping.reload).to be_submitted
  end

  it 'refuses while the submission is being sent to the platform' do
    grouping.update!(sync_status: :sync_processing)

    result = described_class.call(grouping:)

    expect(result.message).to eq(I18n.t('candidate.grouping_reopening.sync_in_progress'))
    expect(grouping.reload).to be_submitted
  end

  it 'refuses a grouping that was not submitted' do
    grouping.update!(submitted_at: nil)

    expect(described_class.call(grouping:)).to be_failure
  end
end
