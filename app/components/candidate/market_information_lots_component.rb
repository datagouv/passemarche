# frozen_string_literal: true

class Candidate::MarketInformationLotsComponent < ViewComponent::Base
  def initialize(consultation_lot_labels:, application_lot_items:, lots_locked: false)
    @consultation_lot_labels = consultation_lot_labels
    @application_lot_items = application_lot_items
    @lots_locked = lots_locked
  end

  private

  attr_reader :consultation_lot_labels, :application_lot_items, :lots_locked

  def consultation_list
    collapsible_list(
      safe_join(consultation_lot_labels.map { |label| collapsible_item(badge(label)) }),
      class: 'fr-badges-group fr-mb-0',
      labelled_by: 'market-information-lots-consultation-title'
    )
  end

  def application_list
    items = application_lot_items.map do |item|
      collapsible_item(
        badge(item[:label], 'market-information-lots__application-badge') + tag.span(item[:name], class: 'market-information-lots__lot-name'),
        class: 'market-information-lots__application-item'
      )
    end
    collapsible_list(
      safe_join(items),
      class: 'market-information-lots__application-list',
      labelled_by: 'market-information-lots-application-title'
    )
  end

  def collapsible_list(items, labelled_by:, **list_options)
    tag.div(
      data: {
        controller: 'collapsible-list',
        collapsible_list_show_more_value: t('shared.collapsible_lots.show_more'),
        collapsible_list_show_less_value: t('shared.collapsible_lots.show_less')
      }
    ) do
      tag.ul(items, **list_options, aria: { labelledby: labelled_by }) + helpers.collapsible_toggle_button(align: :left)
    end
  end

  def collapsible_item(content, **)
    tag.li(content, **, data: { collapsible_list_target: 'item' })
  end

  def badge(label, badge_class = nil)
    tag.p(label, class: ['fr-badge fr-badge--sm', badge_class])
  end
end
