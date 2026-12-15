# frozen_string_literal: true

class Grouping < ApplicationRecord
  include Syncable

  has_paper_trail

  class AlreadySubmittedError < StandardError; end
  class NotSubmittedError < StandardError; end

  belongs_to :public_market

  has_one_attached :attestation

  has_many :grouping_members, dependent: :destroy
  has_many :market_applications, through: :grouping_members
  has_one :mandataire_grouping_member, -> { mandataire }, class_name: 'GroupingMember', inverse_of: :grouping
  has_one :mandataire_market_application, through: :mandataire_grouping_member, source: :market_application

  enum :legal_type, { conjoint: 0, solidaire: 1, conjoint_mandataire_solidaire: 2 }, prefix: true
  enum :submission_mode, { full: 0, partial: 1 }, prefix: true, validate: { allow_nil: true }

  def all_members_done?
    grouping_members.where.not(status: GroupingMember::DONE_STATUSES).none?
  end

  def any_member_started?
    grouping_members.started.exists?
  end

  def any_member_editing?
    grouping_members.exists?(status: %i[in_progress to_complete])
  end

  def any_member_completed?
    grouping_members.status_completed.exists?
  end

  def buyer_submission_at
    return last_submitted_at if sync_failed?

    submitted_at || last_submitted_at
  end

  def composition_confirmed?
    grouping_members.co_traitant.any?(&:invitation_sent?)
  end

  def submitted?
    submitted_at.present?
  end

  def locked?
    submitted? || !public_market.open?
  end

  def submittable?
    !submitted? && composition_confirmed? && all_members_done? && any_member_completed?
  end

  def partially_submittable?
    !submitted? && composition_confirmed? && any_member_started? && !all_members_done?
  end

  def invitations_sent_at
    grouping_members.co_traitant.minimum(:invitation_token_created_at)
  end

  def lots_changes_since(invited_at: invitations_sent_at)
    [invited_at, last_submitted_at].compact.max
  end

  def lots_history(since: lots_changes_since)
    MarketApplicationLotsHistory.new(mandataire_market_application, since:)
  end

  def lots_change(groupement_lot_ids:, solo_lot_ids: [])
    GroupingLotsChange.new(self, groupement_lot_ids:, solo_lot_ids:)
  end

  def reopenable?
    submitted? && public_market.open? && !sync_in_progress?
  end

  def reopened?
    last_submitted_at.present? && !submitted?
  end

  def submit!(mode:)
    raise AlreadySubmittedError if submitted?

    transaction do
      update!(submitted_at: Time.zone.now, submission_mode: mode, sync_status: :sync_pending)
      grouping_members.where(status: GroupingMember::DONE_STATUSES).find_each(&:transmit!)
    end
  end

  def reopen!
    raise NotSubmittedError unless submitted?
    return reopen_after_failed_delivery! if sync_failed?

    transaction do
      grouping_members.status_completed.find_each do |member|
        member.transmit!
        member.record_delivery!(submitted_at:)
      end
      update!(last_submitted_at: submitted_at, submitted_at: nil, submission_mode: nil)
    end
  end

  def mark_delivered!
    transaction do
      update!(sync_status: :sync_completed)
      record_delivery_to_members!
    end
  end

  private

  def record_delivery_to_members!
    grouping_members.select(&:status_transmitted?).each { |member| member.record_delivery!(submitted_at:) }
  end

  def reopen_after_failed_delivery!
    transaction do
      grouping_members.status_transmitted.find_each { |member| member.update!(status: :completed) }
      update!(submitted_at: nil, submission_mode: nil)
    end
  end
end
