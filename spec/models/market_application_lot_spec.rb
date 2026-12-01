# frozen_string_literal: true

require 'rails_helper'

RSpec.describe MarketApplicationLot, type: :model do
  let(:public_market) { create(:public_market, :completed) }
  let(:market_application) { create(:market_application, public_market:) }
  let(:lot) { create(:lot, public_market:) }

  describe 'validations' do
    it 'prevents adding the same lot twice to an application' do
      create(:market_application_lot, market_application:, lot:)
      duplicate = build(:market_application_lot, market_application:, lot:)

      expect(duplicate).not_to be_valid
      expect(duplicate.errors[:lot_id]).to be_present
    end

    it 'allows the same lot on different applications' do
      other_application = create(:market_application, public_market:)
      create(:market_application_lot, market_application:, lot:)
      other = build(:market_application_lot, market_application: other_application, lot:)

      expect(other).to be_valid
    end
  end

  describe 'history' do
    let(:other_lot) { create(:lot, public_market:) }

    def lot_versions
      PaperTrail::Version.where(item_type: 'MarketApplicationLot', market_application_id: market_application.id)
    end

    it 'records the lots added and removed through the lot ids of the application' do
      market_application.update!(lot_ids: [lot.id, other_lot.id])
      market_application.update!(lot_ids: [other_lot.id])

      expect(lot_versions.order(:id).map { |version| [version.event, version.reify(dup: true)&.lot_id] })
        .to eq([['create', nil], ['create', nil], ['destroy', lot.id]])
    end

    it 'records a lot removed from the lots of the application' do
      market_application.lots = [lot, other_lot]
      market_application.lots.delete(lot)

      expect(lot_versions.where(event: 'destroy').map { |version| version.reify.lot_id }).to eq([lot.id])
    end
  end
end
