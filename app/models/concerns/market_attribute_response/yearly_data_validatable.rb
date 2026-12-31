# frozen_string_literal: true

module MarketAttributeResponse::YearlyDataValidatable
  extend ActiveSupport::Concern

  def partially_filled?
    self.class::YEAR_KEYS.any? do |year_key|
      year_data = value&.dig(year_key)
      year_has_any_data?(year_data) && self.class::FIELD_NAMES.any? { |field_name| year_data[field_name].blank? }
    end
  end

  private

  def year_has_any_data?(year_data)
    year_data.is_a?(Hash) && year_data.values.any?(&:present?)
  end

  def valid_positive_integer?(value)
    value.is_a?(Integer) && !value.negative?
  end
end
