# frozen_string_literal: true

module Candidate
  class ReopenIndividualApplication < ApplicationInteractor
    delegate :market_application, to: :context

    def call
      market_application.with_lock do
        ensure_reopenable
        ResetMarketApplication.call!(market_application:)
        market_application.unlock_platform_lots! if market_application.lots_locked?
      end
    end

    private

    def ensure_reopenable
      market_application.public_market.reload
      fail_not_reopenable unless market_application.individual_reopening_allowed?(context.token)
      fail_sync_in_progress if market_application.sync_in_progress?
    end

    def fail_not_reopenable
      context.fail!(errors: { base: [I18n.t('candidate.validations.individual_not_reopenable')] })
    end

    def fail_sync_in_progress
      context.fail!(errors: { base: [I18n.t('candidate.validations.individual_sync_in_progress')] })
    end
  end
end
