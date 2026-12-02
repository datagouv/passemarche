# frozen_string_literal: true

class PurgeRemovedTypologyAnswers < ApplicationInteractor
  delegate :grouping, to: :context

  def call
    grouping.market_applications.find_each(&:purge_inapplicable_data!)
    grouping.grouping_members.where.not(lost_type_codes: []).find_each { |member| member.update!(lost_type_codes: []) }
  end
end
