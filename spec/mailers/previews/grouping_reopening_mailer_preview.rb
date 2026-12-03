# frozen_string_literal: true

class GroupingReopeningMailerPreview < ActionMailer::Preview
  def reopened
    grouping_member = GroupingMember.co_traitant.order(id: :desc).first ||
                      raise('No co_traitant GroupingMember found to preview this mailer. Seed some grouping data first.')

    GroupingReopeningMailer.reopened(grouping_member)
  end
end
