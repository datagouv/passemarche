# frozen_string_literal: true

class GroupingReopeningMailer < ApplicationMailer
  def reopened(grouping_member)
    grouping = grouping_member.grouping
    mandataire = grouping.mandataire_grouping_member
    @market_name = grouping.public_market.name
    @mandataire_name = mandataire.company_name.presence || mandataire.siret
    @body_key = grouping.buyer_submission_at ? 'body' : 'body_without_valid_submission'

    mail(to: grouping_member.email, subject: I18n.t('grouping_reopening_mailer.reopened.subject'))
  end
end
