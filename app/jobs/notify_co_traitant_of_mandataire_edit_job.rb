# frozen_string_literal: true

class NotifyCoTraitantOfMandataireEditJob < ApplicationJob
  queue_as :default

  def perform(grouping_member_id)
    grouping_member = GroupingMember.find_by(id: grouping_member_id)
    return unless grouping_member&.mandataire_edit_settled?

    Candidate::NotifyCoTraitantOfMandataireEdit.call(grouping_member:)
  end
end
