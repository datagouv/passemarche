# frozen_string_literal: true

module Candidate
  class StartMandataireEdition < ApplicationInteractor
    delegate :grouping_member, to: :context

    def call
      context.fail!(message: I18n.t('candidate.market_applications.grouping_locked_error')) if grouping_member.grouping.locked?
      context.fail!(message: I18n.t('candidate.grouping_dashboard.mandataire_edition_not_allowed')) unless grouping_member.co_traitant?

      context.market_application = set_up_application
    end

    private

    def set_up_application
      result = SetUpGroupingMemberApplication.call(grouping_member:)
      context.fail!(message: I18n.t('candidate.grouping_dashboard.mandataire_edition_failed'), errors: result.errors) if result.failure?

      result.market_application
    end
  end
end
