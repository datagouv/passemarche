# frozen_string_literal: true

module MandataireEditable
  extend ActiveSupport::Concern

  def with_edit_lock(by_mandataire:, starts_part: true)
    with_grouping_lock do
      register_edit(by_mandataire:) if starts_part || reload.started?
      yield
    end
  end

  def register_edit(by_mandataire:)
    mark_in_progress! unless mandataire_edit_of_transmitted_form?(by_mandataire)
  end

  def note_edit(by_mandataire:)
    return unless mandataire_edit_of_transmitted_form?(by_mandataire)

    update!(mandataire_edited_at: Time.current)
    mark_in_progress!
    ActiveRecord.after_all_transactions_commit do
      NotifyCoTraitantOfMandataireEditJob.set(wait: MarketApplication::EDIT_SESSION_TIMEOUT).perform_later(id)
    end
  end

  def mandataire_edit_settled?
    mandataire_edited_at.present? && mandataire_edited_at <= MarketApplication::EDIT_SESSION_TIMEOUT.ago
  end

  def consume_mandataire_edit!
    with_lock do
      next false if mandataire_edited_at.nil?

      update!(mandataire_edited_at: nil)
      true
    end
  end

  private

  def mandataire_edit_of_transmitted_form?(by_mandataire)
    by_mandataire && already_transmitted?
  end
end
