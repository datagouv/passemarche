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

  it 'ignores the lots given by the solidaire backfill, which are not a change made by anyone' do
    since = Time.current
    PaperTrail.request(whodunnit: AssignGroupingLotsToSolidaireCoTraitants::WHODUNNIT) do
      market_application.update!(lot_ids: [kept_lot.id, removed_lot.id, added_lot.id])
    end

    expect(history(since:).added_lot_ids).to be_empty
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

  it 'lists as present the lots added since the given time, including a lot removed then put back' do
    since = Time.current
    market_application.update!(lot_ids: [kept_lot.id])
    market_application.update!(lot_ids: [kept_lot.id, removed_lot.id, added_lot.id])

    expect(history(since:).present_added_lot_ids).to contain_exactly(removed_lot.id, added_lot.id)
  end

  it 'does not report a lot added then removed' do
    since = Time.current
    market_application.update!(lot_ids: [kept_lot.id, removed_lot.id, added_lot.id])
    market_application.update!(lot_ids: [kept_lot.id, removed_lot.id])

    expect(history(since:).added_lot_ids).to be_empty
    expect(history(since:).removed_lot_ids).to be_empty
  end

  it 'reports nothing without a starting time' do
    market_application.update!(lot_ids: [kept_lot.id])

    expect(history(since: nil).removed_lot_ids).to be_empty
    expect(history(since: nil).present_added_lot_ids).to be_empty
  end
end
