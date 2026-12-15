# frozen_string_literal: true

module Candidate
  class LockedApplicationPresenter
    def initialize(market_application)
      @market_application = market_application
    end

    def submission_sentence
      held_at = grouping.buyer_submission_at
      if held_at
        I18n.t('candidate.locked_applications.submission', mandataire_name:, date: I18n.l(held_at.to_date))
      else
        I18n.t('candidate.locked_applications.submission_failed_delivery', mandataire_name:, date: I18n.l(grouping.submitted_at.to_date))
      end
    end

    def contact_sentence
      I18n.t('candidate.locked_applications.contact',
        deadline: I18n.l(@market_application.public_market.deadline, format: '%d/%m/%Y à %H:%M'))
    end

    private

    def mandataire_name
      mandataire.company_name.presence || mandataire.siret
    end

    def grouping
      @market_application.grouping_member.grouping
    end

    def mandataire
      grouping.mandataire_grouping_member
    end
  end
end
