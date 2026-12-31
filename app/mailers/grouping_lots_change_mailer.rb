# frozen_string_literal: true

class GroupingLotsChangeMailer < ApplicationMailer
  CTA_ROUTES = {
    'no_lot_left' => [:lot_selection, {}],
    'lot_added' => [:lot_selection, { edit: 1 }]
  }.freeze

  def changed(grouping_member, impact, lot_ids)
    grouping = grouping_member.grouping
    lots = grouping.public_market.lots.where(id: lot_ids).includes(:market_type, :platform_market_type).ordered

    @variant = impact
    @details = { mandataire_name: mandataire_name(grouping), market_name: grouping.public_market.name, lots: lots_label(lots) }
    @url = cta_url(grouping_member)

    mail(to: grouping_member.email, subject: I18n.t("grouping_lots_change_mailer.#{@variant}.subject"))
  end

  private

  def mandataire_name(grouping)
    grouping.mandataire_grouping_member.display_name
  end

  def lots_label(lots)
    labels = lots.map { |lot| I18n.t('grouping_lots_change_mailer.lot_label', number: lot.position, name: lot.name) }
    I18n.t('grouping_lots_change_mailer.lots', count: lots.size, lots: labels.to_sentence)
  end

  def cta_url(grouping_member)
    route, params = CTA_ROUTES[@variant]
    return if route.nil?

    application = grouping_member.market_application
    return candidate_grouping_invitation_url(grouping_member.invitation_token) if application.nil?

    public_send(:"#{route}_candidate_market_application_url", application.identifier, **params)
  end
end
