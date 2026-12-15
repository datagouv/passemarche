# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Grouping, type: :model do
  let(:editor) { create(:editor) }
  let(:public_market) { create(:public_market, :completed, editor:) }

  before do
    allow(SiretValidator).to receive(:valid?).and_return(true)
  end

  describe '#legal_type' do
    it 'accepts conjoint, solidaire and conjoint_mandataire_solidaire' do
      grouping = build(:grouping, public_market:, legal_type: :conjoint)
      expect(grouping).to be_legal_type_conjoint

      grouping.legal_type = :solidaire
      expect(grouping).to be_legal_type_solidaire

      grouping.legal_type = :conjoint_mandataire_solidaire
      expect(grouping).to be_legal_type_conjoint_mandataire_solidaire
    end
  end

  describe '#all_members_done?' do
    it 'is false when at least one member is not completed' do
      grouping = create(:grouping, public_market:)
      create(:grouping_member, :co_traitant, grouping:, status: :in_progress)

      expect(grouping.all_members_done?).to be false
    end

    it 'is true when every member, mandataire included, is completed' do
      grouping = create(:grouping, public_market:)
      grouping.mandataire_grouping_member.update!(status: :completed)
      create(:grouping_member, :co_traitant, grouping:, status: :completed)

      expect(grouping.all_members_done?).to be true
    end
  end

  describe '#any_member_started?' do
    it 'is false when every member is still invited' do
      grouping = create(:grouping, public_market:)
      create(:grouping_member, :co_traitant, grouping:)

      expect(grouping.any_member_started?).to be false
    end

    it 'is true when at least one member is in_progress or completed' do
      grouping = create(:grouping, public_market:)
      create(:grouping_member, :co_traitant, grouping:, status: :in_progress)

      expect(grouping.any_member_started?).to be true
    end

    it 'is true when a member has to complete its application after a lots change' do
      grouping = create(:grouping, public_market:)
      create(:grouping_member, :co_traitant, grouping:, status: :to_complete)

      expect(grouping.any_member_started?).to be true
    end
  end

  describe '#submitted?' do
    it 'is false when submitted_at is nil' do
      grouping = create(:grouping, public_market:)

      expect(grouping.submitted?).to be false
    end

    it 'is true when submitted_at is present' do
      grouping = create(:grouping, public_market:, submitted_at: Time.current)

      expect(grouping.submitted?).to be true
    end
  end

  describe '#locked?' do
    it 'is false while the grouping is being prepared before the deadline' do
      grouping = create(:grouping, public_market:)

      expect(grouping).not_to be_locked
    end

    it 'is true once the grouping has been submitted' do
      grouping = create(:grouping, public_market:, submitted_at: Time.current)

      expect(grouping).to be_locked
    end

    it 'is true once the market deadline is over' do
      grouping = create(:grouping, public_market:)
      public_market.update_column(:deadline, 1.day.ago)

      expect(grouping).to be_locked
    end
  end

  describe '#lots_changes_since' do
    it 'starts from the last submission once the grouping was reopened' do
      grouping = create(:grouping, public_market:, last_submitted_at: 1.hour.ago)
      create(:grouping_member, :co_traitant, grouping:, invitation_token_created_at: 2.days.ago)

      expect(grouping.lots_changes_since).to be_within(1.second).of(1.hour.ago)
    end

    it 'starts from the invitation of a member invited after the last submission' do
      grouping = create(:grouping, public_market:, last_submitted_at: 2.days.ago)

      expect(grouping.lots_changes_since(invited_at: 1.hour.ago)).to be_within(1.second).of(1.hour.ago)
    end
  end

  describe '#submittable? once reopened' do
    let(:grouping) { create(:grouping, public_market:, last_submitted_at: 1.day.ago) }
    let!(:co_traitant) do
      create(:grouping_member, :co_traitant, grouping:, status: :transmitted, invitation_token_created_at: 2.days.ago)
    end

    before { grouping.mandataire_grouping_member.update!(status: :transmitted) }

    it 'is not submittable while nothing has been completed again' do
      expect(grouping).not_to be_submittable
    end

    it 'is submittable once a member completed again and nobody is in progress or to complete' do
      co_traitant.update!(status: :completed)

      expect(grouping).to be_submittable
    end

    it 'is not submittable while a member is to complete' do
      co_traitant.update!(status: :completed)
      grouping.mandataire_grouping_member.update!(status: :to_complete)

      expect(grouping).not_to be_submittable
      expect(grouping).to be_partially_submittable
    end
  end

  describe '#submittable?' do
    it 'is false when not every member is completed' do
      grouping = create(:grouping, public_market:)
      create(:grouping_member, :co_traitant, grouping:, status: :in_progress, invitation_token_created_at: Time.current)

      expect(grouping.submittable?).to be false
    end

    it 'is true when every member is completed and not yet submitted' do
      grouping = create(:grouping, public_market:)
      grouping.mandataire_grouping_member.update!(status: :completed)
      create(:grouping_member, :co_traitant, grouping:, status: :completed, invitation_token_created_at: Time.current)

      expect(grouping.submittable?).to be true
    end

    it 'is false when already submitted' do
      grouping = create(:grouping, public_market:, submitted_at: Time.current)
      grouping.mandataire_grouping_member.update!(status: :completed)
      create(:grouping_member, :co_traitant, grouping:, status: :completed, invitation_token_created_at: Time.current)

      expect(grouping.submittable?).to be false
    end

    it 'is false when the composition is not confirmed yet' do
      grouping = create(:grouping, public_market:)
      grouping.mandataire_grouping_member.update!(status: :completed)
      create(:grouping_member, :co_traitant, grouping:, status: :completed, invitation_token_created_at: nil)

      expect(grouping.submittable?).to be false
    end
  end

  describe '#partially_submittable?' do
    it 'is false when no member has started' do
      grouping = create(:grouping, public_market:)
      create(:grouping_member, :co_traitant, grouping:, invitation_token_created_at: Time.current)

      expect(grouping.partially_submittable?).to be false
    end

    it 'is true when the mandataire alone is completed and every co-traitant is still invited' do
      grouping = create(:grouping, public_market:)
      grouping.mandataire_grouping_member.update!(status: :completed)
      create(:grouping_member, :co_traitant, grouping:, status: :invited, invitation_token_created_at: Time.current)

      expect(grouping.partially_submittable?).to be true
    end

    it 'is true when at least one member started and not everyone is completed' do
      grouping = create(:grouping, public_market:)
      create(:grouping_member, :co_traitant, grouping:, status: :in_progress, invitation_token_created_at: Time.current)

      expect(grouping.partially_submittable?).to be true
    end

    it 'is false when every member is already completed' do
      grouping = create(:grouping, public_market:)
      grouping.mandataire_grouping_member.update!(status: :completed)
      create(:grouping_member, :co_traitant, grouping:, status: :completed, invitation_token_created_at: Time.current)

      expect(grouping.partially_submittable?).to be false
    end

    it 'is false when already submitted' do
      grouping = create(:grouping, public_market:, submitted_at: Time.current)
      create(:grouping_member, :co_traitant, grouping:, status: :in_progress, invitation_token_created_at: Time.current)

      expect(grouping.partially_submittable?).to be false
    end

    it 'is false when the composition is not confirmed yet' do
      grouping = create(:grouping, public_market:)
      create(:grouping_member, :co_traitant, grouping:, status: :in_progress, invitation_token_created_at: nil)

      expect(grouping.partially_submittable?).to be false
    end
  end

  describe '#submit!' do
    it 'sets submitted_at and submission_mode' do
      grouping = create(:grouping, public_market:)
      grouping.mandataire_grouping_member.update!(status: :completed)
      create(:grouping_member, :co_traitant, grouping:, status: :completed, invitation_token_created_at: Time.current)

      expect { grouping.submit!(mode: :full) }
        .to change { grouping.reload.submitted_at }.from(nil)
        .and change { grouping.reload.submission_mode }.from(nil).to('full')
    end

    it 'raises when already submitted' do
      grouping = create(:grouping, public_market:, submitted_at: Time.current)

      expect { grouping.submit!(mode: :full) }.to raise_error(Grouping::AlreadySubmittedError)
    end

    it 'marks the completed members as transmitted and leaves the others untouched' do
      grouping = create(:grouping, public_market:)
      grouping.mandataire_grouping_member.update!(status: :completed)
      in_progress = create(:grouping_member, :co_traitant, grouping:, status: :in_progress, invitation_token_created_at: Time.current)

      grouping.submit!(mode: :partial)

      expect(grouping.mandataire_grouping_member.reload).to be_status_transmitted
      expect(in_progress.reload).to be_status_in_progress
    end

    it 'keeps the date of the submission held by the buyer until the platform receives the new one' do
      previous_submission_at = Time.zone.local(2026, 4, 8, 10)
      grouping = create(:grouping, public_market:, last_submitted_at: previous_submission_at, sync_status: :sync_completed)
      grouping.mandataire_grouping_member.update!(status: :transmitted, transmitted_at: previous_submission_at)

      grouping.submit!(mode: :full)

      expect(grouping.mandataire_grouping_member.reload.transmitted_at).to eq(previous_submission_at)
    end
  end

  describe '#mark_delivered!' do
    let(:previous_submission_at) { Time.zone.local(2026, 4, 8, 10) }
    let(:grouping) { create(:grouping, public_market:, last_submitted_at: previous_submission_at, sync_status: :sync_completed) }
    let(:in_progress) do
      create(:grouping_member, :co_traitant, grouping:, status: :in_progress, transmitted_at: previous_submission_at,
        invitation_token_created_at: 2.days.ago)
    end

    before do
      grouping.mandataire_grouping_member.update!(status: :transmitted, transmitted_at: previous_submission_at)
      in_progress
      grouping.submit!(mode: :partial)
    end

    it 'records which members have their part in the submission received by the platform' do
      grouping.mark_delivered!

      expect(grouping.reload).to be_sync_completed
      expect(grouping.mandataire_grouping_member.reload).to be_part_held_by_buyer
      expect(in_progress.reload).not_to be_part_held_by_buyer
    end
  end

  describe '#submit! after a reopening' do
    it 'sends the new submission to the platform again' do
      grouping = create(:grouping, public_market:, last_submitted_at: 1.day.ago, sync_status: :sync_completed)
      grouping.mandataire_grouping_member.update!(status: :completed)

      grouping.submit!(mode: :full)

      expect(grouping.reload).to be_sync_pending
    end
  end

  describe '#buyer_submission_at' do
    let(:grouping) do
      create(:grouping, public_market:, submitted_at: Time.zone.local(2026, 4, 15, 10), submission_mode: :full,
        last_submitted_at: Time.zone.local(2026, 4, 8, 10), sync_status: :sync_completed)
    end

    it 'is the date of the latest submission once the platform received it' do
      expect(grouping.buyer_submission_at).to eq(Time.zone.local(2026, 4, 15, 10))
    end

    it 'falls back to the previous submission when the platform never received the latest one' do
      grouping.update!(sync_status: :sync_failed)

      expect(grouping.buyer_submission_at).to eq(Time.zone.local(2026, 4, 8, 10))
    end

    it 'is empty when the platform never received any submission' do
      grouping.update!(sync_status: :sync_failed, last_submitted_at: nil)

      expect(grouping.buyer_submission_at).to be_nil
    end
  end

  describe '#reopenable?' do
    let(:grouping) { create(:grouping, public_market:, submitted_at: 1.day.ago, submission_mode: :full, sync_status: :sync_completed) }

    it 'is true once the submission reached the platform, before the deadline' do
      expect(grouping).to be_reopenable
    end

    it 'is true when the delivery to the platform failed' do
      grouping.update!(sync_status: :sync_failed)

      expect(grouping).to be_reopenable
    end

    it 'waits until the submission has been sent to the platform' do
      grouping.update!(sync_status: :sync_processing)

      expect(grouping).not_to be_reopenable
    end
  end

  describe '#reopen!' do
    let(:grouping) { create(:grouping, public_market:, submitted_at: Time.zone.local(2026, 4, 8, 10), submission_mode: :full) }

    it 'keeps the date of the submission held by the buyer and unlocks the grouping' do
      grouping.reopen!

      expect(grouping.reload).to have_attributes(submitted_at: nil, submission_mode: nil,
        last_submitted_at: Time.zone.local(2026, 4, 8, 10))
      expect(grouping).to be_reopened
      expect(grouping).not_to be_locked
    end

    it 'leaves the statuses of the members untouched' do
      grouping.mandataire_grouping_member.update!(status: :transmitted)

      grouping.reopen!

      expect(grouping.mandataire_grouping_member.reload).to be_status_transmitted
    end

    context 'when the platform never received the submission' do
      before do
        grouping.update!(sync_status: :sync_failed)
        grouping.mandataire_grouping_member.update!(status: :transmitted)
      end

      it 'does not count it as a submission held by the buyer' do
        grouping.reopen!

        expect(grouping.reload).to have_attributes(submitted_at: nil, last_submitted_at: nil)
        expect(grouping).not_to be_reopened
      end

      it 'lets the mandataire submit the same application again' do
        grouping.reopen!

        expect(grouping.mandataire_grouping_member.reload).to be_status_completed
      end

      it 'does not count the members as held by the buyer' do
        grouping.reopen!

        expect(grouping.mandataire_grouping_member.reload).not_to be_part_held_by_buyer
      end
    end

    context 'when the platform never received a new submission' do
      let(:previous_submission_at) { Time.zone.local(2026, 4, 1, 10) }
      let(:co_traitant) do
        create(:grouping_member, :co_traitant, grouping:, status: :completed, invitation_token_created_at: 2.days.ago)
      end

      before do
        grouping.update!(submitted_at: nil, submission_mode: nil, last_submitted_at: previous_submission_at)
        grouping.mandataire_grouping_member.update!(status: :transmitted, transmitted_at: previous_submission_at)
        co_traitant
        grouping.submit!(mode: :full)
        grouping.update!(sync_status: :sync_failed)
      end

      it 'keeps as held by the buyer the members whose part is in the previous submission' do
        grouping.reopen!

        expect(grouping.reload.buyer_submission_at).to eq(previous_submission_at)
        expect(grouping.mandataire_grouping_member.reload).to be_part_held_by_buyer
        expect(co_traitant.reload).not_to be_part_held_by_buyer
      end

      it 'lets the mandataire submit the members again' do
        grouping.reopen!

        expect(grouping.mandataire_grouping_member.reload).to be_status_completed
        expect(co_traitant.reload).to be_status_completed
      end
    end

    it 'counts as transmitted the members of a grouping submitted before the transmitted status existed' do
      grouping.mandataire_grouping_member.update!(status: :completed)

      grouping.reopen!

      expect(grouping.mandataire_grouping_member.reload).to be_status_transmitted
    end

    it 'raises when the grouping is not submitted' do
      grouping.update!(submitted_at: nil)

      expect { grouping.reopen! }.to raise_error(Grouping::NotSubmittedError)
    end

    it 'is no longer reopened once submitted again' do
      grouping.reopen!
      grouping.mandataire_grouping_member.update!(status: :completed)
      grouping.submit!(mode: :full)

      expect(grouping).not_to be_reopened
    end
  end

  describe 'history' do
    it 'records the creation, updates and destruction of the grouping' do
      grouping = create(:grouping, public_market:)
      grouping.update!(legal_type: :solidaire)
      grouping.destroy!

      expect(PaperTrail::Version.where(item_type: 'Grouping', item_id: grouping.id)
        .order(:id).pluck(:event)).to eq(%w[create update destroy])
    end
  end
end
