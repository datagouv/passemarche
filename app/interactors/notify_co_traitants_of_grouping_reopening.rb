# frozen_string_literal: true

class NotifyCoTraitantsOfGroupingReopening < ApplicationInteractor
  delegate :grouping, to: :context

  def call
    grouping.grouping_members.co_traitant.find_each do |member|
      GroupingReopeningMailer.reopened(member).deliver_later if member.invitation_sent?
    end
  end
end
