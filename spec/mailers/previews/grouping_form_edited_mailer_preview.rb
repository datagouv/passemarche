# frozen_string_literal: true

class GroupingFormEditedMailerPreview < ActionMailer::Preview
  def edited
    grouping_member = GroupingMember.co_traitant.where.not(market_application_id: nil).order(id: :desc).first ||
                      raise('No co_traitant GroupingMember with an application found to preview this mailer. Seed some grouping data first.')

    GroupingFormEditedMailer.edited(grouping_member)
  end
end
