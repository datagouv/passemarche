# frozen_string_literal: true

module MarketPresenterConcern
  def group_by_subcategory(market_attributes)
    market_attributes
      .group_by(&:subcategory_key)
      .transform_values { |subcategory_attrs| subcategory_attrs.map(&:key) }
  end

  def field_by_key(key)
    fields_by_key[key.to_s]
  end

  def fields_by_key
    @fields_by_key ||= MarketAttribute.includes(:market_types).index_by(&:key)
  end

  def market_types_label
    @market_types_label ||= market_type_codes
      .map { |c| I18n.t("market_types.#{c}", default: c.humanize) }
      .join(', ')
  end
end
