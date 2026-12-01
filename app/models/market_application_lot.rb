# frozen_string_literal: true

class MarketApplicationLot < ApplicationRecord
  has_paper_trail on: %i[create destroy], meta: { market_application_id: :market_application_id }

  belongs_to :market_application
  belongs_to :lot

  validates :lot_id, uniqueness: { scope: :market_application_id }
end
