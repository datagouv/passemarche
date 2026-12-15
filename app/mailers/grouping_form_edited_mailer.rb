# frozen_string_literal: true

class GroupingFormEditedMailer < ApplicationMailer
  def edited(grouping_member)
    @mandataire_name = mandataire_name(grouping_member.grouping)
    @market_name = grouping_member.public_market.name
    @form_url = step_candidate_market_application_url(grouping_member.market_application.identifier, :summary)

    mail(to: grouping_member.email, subject: I18n.t('grouping_form_edited_mailer.edited.subject'))
  end

  private

  def mandataire_name(grouping)
    mandataire = grouping.mandataire_grouping_member
    mandataire.company_name.presence || mandataire.siret
  end
end
