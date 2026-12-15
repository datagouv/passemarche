# frozen_string_literal: true

module Candidate
  class LockedApplicationPresenter
    def initialize(market_application)
      @market_application = market_application
    end

    def explanation
      held_at = grouping.buyer_submission_at
      if held_at
        I18n.t('candidate.locked_applications.explanation', **explanation_values(held_at))
      else
        I18n.t('candidate.locked_applications.explanation_failed_delivery', **explanation_values(grouping.submitted_at))
      end
    end

    private

    def explanation_values(submission_at)
      {
        mandataire_name: mandataire.company_name.presence || mandataire.siret,
        date: I18n.l(submission_at.to_date),
        deadline: I18n.l(@market_application.public_market.deadline, format: '%d/%m/%Y à %H:%M')
      }
    end

    def grouping
      @market_application.grouping_member.grouping
    end

    def mandataire
      grouping.mandataire_grouping_member
    end
  end
end
