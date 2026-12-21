# frozen_string_literal: true

class Candidate::MarketInformationLotsComponent < ViewComponent::Base
  def initialize(consultation_lot_labels:, application_lot_labels:, lots_locked: false)
    @consultation_lot_labels = consultation_lot_labels
    @application_lot_labels = application_lot_labels
    @lots_locked = lots_locked
  end

  private

  attr_reader :consultation_lot_labels, :application_lot_labels, :lots_locked

  def badge_list(labels, labelled_by:, badge_class: nil)
    tag.div(
      data: {
        controller: 'collapsible-list',
        collapsible_list_show_more_value: t('shared.collapsible_lots.show_more'),
        collapsible_list_show_less_value: t('shared.collapsible_lots.show_less')
      }
    ) do
      badges = safe_join(labels.map { |label| badge(label, badge_class) })
      list = tag.ul(badges, class: 'fr-badges-group fr-mb-0', aria: { labelledby: labelled_by })
      list + helpers.collapsible_toggle_button(align: :left)
    end
  end

  def badge(label, badge_class)
    tag.li(data: { collapsible_list_target: 'item' }) do
      tag.p(label, class: ['fr-badge fr-badge--sm', badge_class])
    end
  end
end
