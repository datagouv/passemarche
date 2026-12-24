# frozen_string_literal: true

class Grouping::FieldsProgressComponent < ViewComponent::Base
  def initialize(market_application:)
    @market_application = market_application
  end

  private

  attr_reader :market_application

  def label
    application = MarketApplicationPresenter.new(market_application)
    t('candidate.lot_selection.fields_count', filled: application.filled_fields_count, total: application.total_fields_count)
  end
end
