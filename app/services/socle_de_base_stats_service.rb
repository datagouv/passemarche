# frozen_string_literal: true

class SocleDeBaseStatsService < ApplicationService
  Stats = Struct.new(:total_count, :api_count, :manual_count, :mandatory_count, :count_by_market_type)

  def call
    Stats.new(
      total_count:,
      api_count:,
      manual_count:,
      mandatory_count:,
      count_by_market_type:
    )
  end

  private

  def total_count
    @total_count ||= MarketAttribute.active.count
  end

  def api_count
    @api_count ||= MarketAttribute.active.from_api.count
  end

  def manual_count
    total_count - api_count
  end

  def mandatory_count
    @mandatory_count ||= MarketAttribute.active.mandatory.count
  end

  def count_by_market_type
    counts = MarketAttribute.active.joins(:market_types).group('market_types.code').count
    MarketType.active.order(:code).pluck(:code).index_with { |code| counts.fetch(code, 0) }
  end
end
