# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Candidate::NotifyCoTraitantsOfLotsChange, type: :interactor do
  let(:public_market) { create(:public_market, :completed) }
  let(:removed_lot) { create(:lot, public_market:) }
  let(:kept_lot) { create(:lot, public_market:) }
  let(:grouping) { create(:grouping, public_market:, legal_type: :conjoint) }
  let(:touched_member) { create(:grouping_member, :co_traitant, grouping:) }
  let(:lots_change) do
    instance_double(GroupingLotsChange, impacts: { touched_member => :no_lot_left })
  end

  before do
    allow(SiretValidator).to receive(:valid?).and_return(true)
    allow(lots_change).to receive(:lots_concerning).with(touched_member).and_return([removed_lot])
  end

  it 'sends one email to each co-traitant touched by the change, naming its lots' do
    expect { described_class.call(lots_change:) }
      .to have_enqueued_mail(GroupingLotsChangeMailer, :changed).with(touched_member, 'no_lot_left', [removed_lot.id]).once
  end

  it 'sends nothing without change' do
    expect { described_class.call(lots_change: nil) }.not_to have_enqueued_mail(GroupingLotsChangeMailer, :changed)
  end
end
