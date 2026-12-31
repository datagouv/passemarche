# frozen_string_literal: true

require 'rails_helper'

RSpec.describe AssignGroupingLotsToSolidaireCoTraitants do
  let(:public_market) { create(:public_market, :completed) }
  let(:groupement_lots) { create_list(:lot, 2, public_market:) }
  let(:legal_type) { :solidaire }
  let(:created_before) { 1.minute.from_now }
  let(:mandataire_application) { create(:market_application, public_market:, application_mode: :groupement) }
  let(:grouping) { create(:grouping, public_market:, mandataire_market_application: mandataire_application, legal_type:) }

  before do
    allow(SiretValidator).to receive(:valid?).and_return(true)
    mandataire_application.lots = groupement_lots
  end

  def co_traitant_application(lots: [])
    application = create(:market_application, public_market:, application_mode: :groupement)
    application.lots = lots
    create(:grouping_member, :co_traitant, grouping:, market_application: application, status: :transmitted)
    application
  end

  it 'gives every lot of the grouping to a solidaire co-traitant who has none' do
    application = co_traitant_application

    result = described_class.call(created_before:)

    expect(application.reload.lots).to match_array(groupement_lots)
    expect(result.assigned_count).to eq(1)
  end

  it 'keeps the status of the co-traitant' do
    application = co_traitant_application

    described_class.call(created_before:)

    expect(application.grouping_member.reload).to be_status_transmitted
  end

  it 'leaves a co-traitant who already has lots untouched, so that it can run again' do
    application = co_traitant_application(lots: [groupement_lots.first])

    result = described_class.call(created_before:)

    expect(application.reload.lots).to contain_exactly(groupement_lots.first)
    expect(result.assigned_count).to eq(0)
  end

  it 'leaves a co-traitant whose application was created after the switch, who chooses its lots' do
    application = co_traitant_application

    result = described_class.call(created_before: 1.hour.ago)

    expect(application.reload.lots).to be_empty
    expect(result.assigned_count).to eq(0)
  end

  it 'leaves a co-traitant who already had lots and lost them all, who chooses again' do
    application = co_traitant_application(lots: [groupement_lots.first])
    application.lots = []

    described_class.call(created_before:)

    expect(application.reload.lots).to be_empty
  end

  it 'does not count a co-traitant whose grouping has no lot' do
    mandataire_application.lots = []
    co_traitant_application

    expect(described_class.call(created_before:).assigned_count).to eq(0)
  end

  it 'fails without the switch date' do
    expect(described_class.call).to be_failure
  end

  it 'leaves the invited co-traitants without application untouched' do
    create(:grouping_member, :co_traitant, grouping:, market_application: nil)

    expect(described_class.call(created_before:).assigned_count).to eq(0)
  end

  it 'records the assignment in the lots history of the co-traitant' do
    application = co_traitant_application

    described_class.call(created_before:)

    versions = PaperTrail::Version.where(item_type: 'MarketApplicationLot', market_application_id: application.id)
    expect(versions.pluck(:event, :whodunnit)).to all(eq(['create', described_class::WHODUNNIT]))
  end

  context 'with a conjoint grouping' do
    let(:legal_type) { :conjoint }

    it 'leaves the co-traitants untouched' do
      application = co_traitant_application

      described_class.call(created_before:)

      expect(application.reload.lots).to be_empty
    end
  end
end
