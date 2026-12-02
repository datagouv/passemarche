# frozen_string_literal: true

require 'rails_helper'

RSpec.describe MarketApplicationLotsHistory do
  let(:public_market) { create(:public_market, :completed) }
  let(:market_application) { create(:market_application, public_market:) }
  let(:kept_lot) { create(:lot, public_market:) }
  let(:removed_lot) { create(:lot, public_market:) }
  let(:added_lot) { create(:lot, public_market:) }

  before { market_application.update!(lot_ids: [kept_lot.id, removed_lot.id]) }

  def history(since:)
    described_class.new(market_application.reload, since:)
  end

  it 'lists the lots added and removed since the given time' do
    since = Time.current
    market_application.update!(lot_ids: [kept_lot.id, added_lot.id])

    expect(history(since:).added_lot_ids).to eq([added_lot.id])
    expect(history(since:).removed_lot_ids).to eq([removed_lot.id])
  end

  it 'ignores the changes made before the given time' do
    market_application.update!(lot_ids: [kept_lot.id])

    expect(history(since: 1.minute.from_now).removed_lot_ids).to be_empty
  end

  it 'does not report a lot removed then put back' do
    since = Time.current
    market_application.update!(lot_ids: [kept_lot.id])
    market_application.update!(lot_ids: [kept_lot.id, removed_lot.id])

    expect(history(since:).removed_lot_ids).to be_empty
    expect(history(since:).added_lot_ids).to be_empty
  end

  it 'reports the lots an application created after the given time no longer holds' do
    since = Time.current
    late_application = create(:market_application, public_market:, lot_ids: [kept_lot.id, removed_lot.id])
    late_application.update!(lot_ids: [kept_lot.id])

    expect(described_class.new(late_application, since:).dropped_lot_ids).to eq([removed_lot.id])
  end

  it 'does not report a lot added then removed' do
    since = Time.current
    market_application.update!(lot_ids: [kept_lot.id, removed_lot.id, added_lot.id])
    market_application.update!(lot_ids: [kept_lot.id, removed_lot.id])

    expect(history(since:).added_lot_ids).to be_empty
    expect(history(since:).removed_lot_ids).to be_empty
  end

  it 'dates the last change' do
    since = Time.current
    travel_to(1.hour.from_now) { market_application.update!(lot_ids: [kept_lot.id]) }

    expect(history(since:).changed_at).to be_within(1.second).of(1.hour.from_now)
  end

  it 'reports nothing without a starting time' do
    market_application.update!(lot_ids: [kept_lot.id])

    expect(history(since: nil).removed_lot_ids).to be_empty
    expect(history(since: nil).changed_at).to be_nil
  end
end
