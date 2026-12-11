# frozen_string_literal: true

class MarkGroupingAsReopened < ApplicationInteractor
  delegate :grouping, to: :context

  def call
    fail_with(:market_closed) unless grouping.public_market.open?

    grouping.with_lock do
      fail_with(:sync_in_progress) if grouping.sync_in_progress?
      grouping.reopen!
    end
  rescue Grouping::NotSubmittedError
    fail_with(:not_submitted)
  end

  private

  def fail_with(reason)
    context.fail!(message: I18n.t("candidate.grouping_reopening.#{reason}"))
  end
end
