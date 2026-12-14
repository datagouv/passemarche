# frozen_string_literal: true

module Candidate
  class GroupingSubmissionConfirmationPresenter
    SCOPE = 'candidate.grouping_submissions.confirmation'

    attr_reader :grouping

    delegate :sync_failed?, to: :grouping

    def initialize(grouping)
      @grouping = grouping
    end

    def title
      return I18n.t("#{SCOPE}.sync_failed.title") if sync_failed?
      return I18n.t("#{SCOPE}.resubmitted_title") if resubmitted?

      I18n.t("#{SCOPE}.title")
    end

    def lead_sentences
      [replaced_submission_sentence, I18n.t("#{SCOPE}.body"), attestation_sentence].compact
    end

    def co_traitants_sentence
      return I18n.t("#{SCOPE}.co_traitants_locked_again") if resubmitted?

      I18n.t("#{SCOPE}.co_traitants_notified")
    end

    def attestation
      grouping.attestation if grouping.attestation.attached?
    end

    private

    def resubmitted?
      grouping.last_submitted_at.present?
    end

    def replaced_submission_sentence
      I18n.t("#{SCOPE}.replaces", date: I18n.l(grouping.last_submitted_at.to_date)) if resubmitted?
    end

    def attestation_sentence
      return unless attestation

      I18n.t(resubmitted? ? "#{SCOPE}.new_attestation_hint" : "#{SCOPE}.attestation_hint")
    end
  end
end
