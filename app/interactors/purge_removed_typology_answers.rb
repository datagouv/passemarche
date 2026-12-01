# frozen_string_literal: true

class PurgeRemovedTypologyAnswers < ApplicationInteractor
  delegate :grouping, to: :context

  def call
    grouping.market_applications.find_each(&:purge_inapplicable_data!)
  end
end
