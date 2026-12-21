# frozen_string_literal: true

class PurgeRemovedTypologyAnswers < ApplicationInteractor
  delegate :grouping, to: :context

  def call
    grouping.market_applications.find_each(&:purge_inapplicable_data!)
    grouping.grouping_members.find_each(&:forget_lots_changes!)
  end
end
