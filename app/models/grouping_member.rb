# frozen_string_literal: true

class GroupingMember < ApplicationRecord
  has_paper_trail skip: %i[invitation_token],
    meta: { invitation_token_digest: ->(member) { digest_invitation_token(member.invitation_token) } }

  belongs_to :grouping
  belongs_to :public_market
  belongs_to :market_application, optional: true, dependent: :destroy

  enum :role, { mandataire: 0, co_traitant: 1 }
  enum :status, { invited: 0, to_prepare: 1, in_progress: 2, completed: 3, to_complete: 4, transmitted: 5 }, prefix: true
  enum :to_complete_reason, { lots_removed: 'lots_removed', lot_added: 'lot_added' }, prefix: true,
    validate: { allow_nil: true }

  STARTED_STATUSES = %w[in_progress completed to_complete transmitted].freeze
  DONE_STATUSES = %w[completed transmitted].freeze
  EDIT_SESSION_TIMEOUT = 30.minutes

  scope :started, -> { where(status: STARTED_STATUSES) }
  scope :mandataire_for, ->(public_market:, siret:) { mandataire.where(public_market:, siret:) }

  before_validation :set_public_market
  before_destroy :abort_if_completed
  after_create_commit :enqueue_company_name_resolution, if: :co_traitant?
  after_commit :schedule_mandataire_edit_notification, if: :mandataire_edit_just_recorded?

  normalizes :siret, with: ->(siret) { siret.strip }

  validates :siret, presence: true, siret: true
  validates :siret, uniqueness: { scope: :grouping_id }
  validates :siret, uniqueness: { scope: :public_market_id, conditions: -> { mandataire } }, if: :mandataire?
  validates :email, presence: true, email: true, if: :co_traitant?
  validates :grouping_id, uniqueness: { scope: :role }, if: :mandataire?
  validates :market_application, presence: true, if: :mandataire?
  validates :status_before_to_complete, inclusion: { in: statuses.keys }, allow_nil: true
  validate :siret_not_mandataire, if: :co_traitant?

  def self.digest_invitation_token(invitation_token)
    return if invitation_token.blank?

    OpenSSL::Digest::SHA256.hexdigest(invitation_token)
  end

  def self.removed_with_invitation_token(invitation_token)
    return if invitation_token.blank?

    PaperTrail::Version
      .where(item_type: name, event: 'destroy', invitation_token_digest: digest_invitation_token(invitation_token))
      .order(:id)
      .last&.reify
  end

  def display_name
    company_name.presence || siret
  end

  def invitation_sent?
    invitation_token_created_at.present?
  end

  def invitation_expired?
    return false unless invitation_sent?

    grouping.locked?
  end

  def declared_lots
    market_application&.declared_lots || Lot.none
  end

  def mark_connected!
    status_to_prepare! if status_invited?
  end

  def mark_in_progress!
    update!(status: :in_progress, status_before_to_complete: nil, type_codes_before_to_complete: []) unless status_in_progress?
  end

  def with_edit_lock(access:)
    with_grouping_lock do
      register_edit(access:)
      yield
    end
  end

  def register_edit(access:)
    forget_mandataire_edit! if access.own?
    mark_in_progress! unless delegated_edit_of_transmitted_form?(access)
  end

  def note_edit(access:)
    update!(mandataire_edited_at: Time.current) if delegated_edit_of_transmitted_form?(access)
  end

  def forget_mandataire_edit!
    update!(mandataire_edited_at: nil) if mandataire_edited_at?
  end

  def mandataire_edit_settled?
    mandataire_edited_at.present? && mandataire_edited_at <= EDIT_SESSION_TIMEOUT.ago
  end

  def consume_mandataire_edit!
    with_lock do
      next false if mandataire_edited_at.nil?

      update!(mandataire_edited_at: nil)
      true
    end
  end

  def with_grouping_lock
    grouping.with_lock do
      next false if grouping.locked?

      yield
    end
  end

  def mark_completed!
    update!(status: :completed, status_before_to_complete: nil, type_codes_before_to_complete: [])
  end

  def started?
    STARTED_STATUSES.include?(status)
  end

  def done?
    DONE_STATUSES.include?(status)
  end

  def transmit!
    update!(status: :transmitted, status_before_to_complete: nil)
  end

  def record_delivery!(submitted_at:)
    update!(transmitted_at: submitted_at)
  end

  def part_held_by_buyer?
    transmitted_at.present? && transmitted_at == grouping.buyer_submission_at
  end

  def form_entry_step(market_with_lots: public_market.lots.exists?)
    return :company_identification unless started?

    market_with_lots ? :lot_selection : :market_information
  end

  def already_transmitted?
    done? || market_application&.completed? || false
  end

  def mark_to_complete!(reason:)
    update!(status: :to_complete, to_complete_reason: reason, to_complete_at: Time.current,
      status_before_to_complete: nil, type_codes_before_to_complete: [])
  end

  def withdraw_lots!(lot_ids)
    withdrawn_ids = market_application.lot_ids & lot_ids
    return if withdrawn_ids.empty?

    market_application.lots.delete(Lot.where(id: withdrawn_ids))
    update!(withdrawn_lot_ids: withdrawn_lot_ids | withdrawn_ids)
  end

  def restore_withdrawn_lots!(lot_ids)
    restored_lot_ids = withdrawn_lot_ids & lot_ids
    return if restored_lot_ids.empty?

    type_codes_before = type_codes_answered_before_withdrawal
    market_application.lots << Lot.where(id: restored_lot_ids)
    record_restored_lots(withdrawn_lot_ids - restored_lot_ids)
    follow_own_lots_change!(type_codes_before:, type_codes_after: market_application.applicable_market_type_codes)
  end

  def forget_lots_changes!
    update!(withdrawn_lot_ids: [], lost_type_codes: [])
  end

  def record_lots_change!(removal:, lost_type_codes:)
    changed_at = Time.current
    update!(lots_changed_at: changed_at, lots_removed_at: removal ? changed_at : lots_removed_at,
      lost_type_codes: self.lost_type_codes | lost_type_codes)
  end

  def follow_own_lots_change!(type_codes_before:, type_codes_after:)
    if done? && (type_codes_after - type_codes_before).any?
      hold_for_new_typology!(type_codes_before)
    elsif done?
      follow_transmitted_lots
    else
      restore_status_if_back_to(type_codes_after)
    end
  end

  def restore_status_if_back_to_known_typologies!
    return unless holding_for_new_typology?

    restore_status_if_back_to(market_application.reload.applicable_market_type_codes)
  end

  def holding_for_new_typology?
    status_to_complete? && status_before_to_complete.present?
  end

  private

  def type_codes_answered_before_withdrawal
    market_application.applicable_market_type_codes | lost_type_codes
  end

  def record_restored_lots(still_withdrawn_lot_ids)
    update!(withdrawn_lot_ids: still_withdrawn_lot_ids,
      lost_type_codes: lost_type_codes - market_application.applicable_market_type_codes,
      lots_removed_at: still_withdrawn_lot_ids.empty? ? nil : lots_removed_at)
  end

  def hold_for_new_typology!(type_codes_before)
    update!(status: :to_complete, to_complete_reason: :lot_added, to_complete_at: Time.current,
      status_before_to_complete: transmitted_but_for_lots? ? 'transmitted' : status, type_codes_before_to_complete: type_codes_before)
  end

  def transmitted_but_for_lots?
    status_transmitted? || (status_completed? && status_before_to_complete == 'transmitted')
  end

  def follow_transmitted_lots
    return unless transmitted_but_for_lots?

    if lots_unchanged_since_transmission?
      update!(status: :transmitted, status_before_to_complete: nil)
    else
      update!(status: :completed, status_before_to_complete: 'transmitted')
    end
  end

  def lots_unchanged_since_transmission?
    return false if transmitted_at.nil?

    history = MarketApplicationLotsHistory.new(market_application, since: transmitted_at)
    history.added_lot_ids.empty? && history.removed_lot_ids.empty?
  end

  def delegated_edit_of_transmitted_form?(access)
    access.delegated? && already_transmitted?
  end

  def mandataire_edit_just_recorded?
    saved_change_to_mandataire_edited_at? && mandataire_edited_at.present?
  end

  def schedule_mandataire_edit_notification
    NotifyCoTraitantOfMandataireEditJob.set(wait: EDIT_SESSION_TIMEOUT).perform_later(id)
  end

  def restore_status_if_back_to(type_codes)
    return unless holding_for_new_typology?
    return if (type_codes - type_codes_before_to_complete).any?

    update!(status: status_before_to_complete, status_before_to_complete: nil, type_codes_before_to_complete: [])
    follow_transmitted_lots
  end

  def set_public_market
    self.public_market_id = grouping.public_market_id if grouping
  end

  def enqueue_company_name_resolution
    ResolveGroupingMemberCompanyNameJob.perform_later(id)
  end

  def siret_not_mandataire
    mandataire_siret = grouping&.mandataire_grouping_member&.siret
    return if siret != mandataire_siret

    errors.add(:siret, :same_as_mandataire)
  end

  def abort_if_completed
    return unless already_transmitted?

    errors.add(:base, I18n.t('candidate.validations.grouping_member_already_completed'))
    throw :abort
  end
end
