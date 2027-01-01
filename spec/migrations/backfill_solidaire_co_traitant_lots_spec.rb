# frozen_string_literal: true

require 'rails_helper'
require Rails.root.join('db/migrate/20261231140000_backfill_solidaire_co_traitant_lots')

RSpec.describe BackfillSolidaireCoTraitantLots do
  let(:public_market) { create(:public_market, :completed) }
  let(:groupement_lots) { create_list(:lot, 2, public_market:) }
  let(:mandataire_application) { create(:market_application, public_market:, application_mode: :groupement) }
  let(:grouping) { create(:grouping, public_market:, mandataire_market_application: mandataire_application, legal_type: :solidaire) }
  let(:co_traitant_application) { create(:market_application, public_market:, application_mode: :groupement) }

  before do
    allow(SiretValidator).to receive(:valid?).and_return(true)
    mandataire_application.lots = groupement_lots
    create(:grouping_member, :co_traitant, grouping:, market_application: co_traitant_application, status: :transmitted)
  end

  it 'gives every lot of the grouping to the existing solidaire co-traitants' do
    ActiveRecord::Migration.suppress_messages { described_class.new.up }

    expect(co_traitant_application.reload.lots).to match_array(groupement_lots)
  end

  it 'leaves the lots in place on rollback' do
    ActiveRecord::Migration.suppress_messages do
      described_class.new.up
      described_class.new.down
    end

    expect(co_traitant_application.reload.lots).to match_array(groupement_lots)
  end
end
