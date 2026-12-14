# frozen_string_literal: true

module Candidate
  class LockedApplicationPresenter
    def initialize(market_application)
      @market_application = market_application
    end

    def explanation
      I18n.t('candidate.locked_applications.explanation',
        mandataire_name: mandataire.company_name.presence || mandataire.siret,
        date: I18n.l(grouping.buyer_submission_at.to_date),
        deadline: I18n.l(@market_application.public_market.deadline, format: '%d/%m/%Y à %H:%M'))
    end

    private

    def grouping
      @market_application.grouping_member.grouping
    end

    def mandataire
      grouping.mandataire_grouping_member
    end
  end
end
