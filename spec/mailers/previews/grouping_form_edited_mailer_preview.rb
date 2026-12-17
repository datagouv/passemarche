# frozen_string_literal: true

class GroupingFormEditedMailerPreview < ActionMailer::Preview
  def edited
    GroupingFormEditedMailer.edited(grouping_member)
  end

  def transmitted
    GroupingFormEditedMailer.transmitted(grouping_member)
  end

  private

  def grouping_member
    GroupingMember.co_traitant.where.not(market_application_id: nil).order(id: :desc).first ||
      raise('No co_traitant GroupingMember with an application found to preview this mailer. Seed some grouping data first.')
  end
end
