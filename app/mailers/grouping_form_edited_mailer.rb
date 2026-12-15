# frozen_string_literal: true

class GroupingFormEditedMailer < ApplicationMailer
  def edited(grouping_member)
    @mandataire_name = grouping_member.grouping.mandataire_grouping_member.display_name
    @market_name = grouping_member.public_market.name
    @form_url = step_candidate_market_application_url(grouping_member.market_application.identifier, :summary)

    mail(to: grouping_member.email, subject: I18n.t('grouping_form_edited_mailer.edited.subject'))
  end
end
