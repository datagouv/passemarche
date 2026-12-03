# frozen_string_literal: true

class MarkGroupingAsReopened < ApplicationInteractor
  delegate :grouping, to: :context

  def call
    fail_with(:market_closed) unless grouping.public_market.open?

    grouping.with_lock { grouping.reopen! }
  rescue Grouping::NotSubmittedError
    fail_with(:not_submitted)
  end

  private

  def fail_with(reason)
    context.fail!(message: I18n.t("candidate.grouping_reopening.#{reason}"))
  end
end
