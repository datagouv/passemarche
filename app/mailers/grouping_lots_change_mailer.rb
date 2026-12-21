# frozen_string_literal: true

class GroupingLotsChangeMailer < ApplicationMailer
  CTA_ROUTES = {
    'no_lot_left' => [:lot_selection, {}],
    'lot_added' => [:lot_selection, { edit: 1 }],
    'new_typology' => [:grouping_dashboard, {}]
  }.freeze

  def changed(grouping_member, impact, lot_ids)
    grouping = grouping_member.grouping
    lots = grouping.public_market.lots.where(id: lot_ids).includes(:market_type, :platform_market_type).ordered

    @variant = variant_for(grouping, impact)
    @details = { mandataire_name: mandataire_name(grouping), market_name: grouping.public_market.name,
                 lots: lots_label(lots), typology: typology(lots) }
    @url = cta_url(grouping_member)

    mail(to: grouping_member.email, subject: I18n.t("grouping_lots_change_mailer.#{@variant}.subject"))
  end

  private

  def variant_for(grouping, impact)
    grouping.legal_type_solidaire? && impact == 'lot_added' ? 'solidaire_lot_added' : impact
  end

  def mandataire_name(grouping)
    mandataire = grouping.mandataire_grouping_member
    mandataire.company_name.presence || mandataire.siret
  end

  def lots_label(lots)
    labels = lots.map { |lot| I18n.t('grouping_lots_change_mailer.lot_label', number: lot.position, name: lot.name) }
    I18n.t('grouping_lots_change_mailer.lots', count: lots.size, lots: labels.to_sentence)
  end

  def typology(lots)
    lots.filter_map(&:effective_market_type).uniq.map { |type| I18n.t("market_types.#{type.code}", default: type.code.humanize) }.to_sentence
  end

  def cta_url(grouping_member)
    route, params = CTA_ROUTES[@variant]
    return if route.nil?

    application = grouping_member.market_application
    return candidate_grouping_invitation_url(grouping_member.invitation_token) if application.nil?

    public_send(:"#{route}_candidate_market_application_url", application.identifier, **params)
  end
end
