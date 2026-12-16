# frozen_string_literal: true

require 'rails_helper'

RSpec.describe PurgeRemovedTypologyAnswers, type: :interactor do
  let(:public_market) { create(:public_market, :completed, :multi_type) }
  let(:works_lot) { public_market.lots.find_by!(name: 'Gros œuvre') }
  let(:services_lot) { public_market.lots.find_by!(name: 'Prestations SI') }
  let(:works_attribute) do
    create(:market_attribute, public_markets: [public_market], market_types: [MarketType.find_by!(code: 'works')])
  end
  let(:mandataire_application) { create(:market_application, public_market:, application_mode: :groupement) }
  let(:grouping) { create(:grouping, public_market:, mandataire_market_application: mandataire_application, legal_type: :conjoint) }
  let(:co_traitant_application) do
    create(:market_application, public_market:, siret: '80245139600027', application_mode: :groupement)
  end

  before do
    allow(SiretValidator).to receive(:valid?).and_return(true)
    mandataire_application.lots = [services_lot]
    co_traitant_application.lots = [services_lot]
    create(:grouping_member, :co_traitant, grouping:, market_application: co_traitant_application,
      siret: co_traitant_application.siret)
    [mandataire_application, co_traitant_application].each do |application|
      MarketAttributeResponse.build_for_attribute(works_attribute, market_application: application).save!
    end
  end

  it 'destroys the responses kept for the lot types no longer declared by each member' do
    described_class.call(grouping:)

    expect(mandataire_application.market_attribute_responses.reload).to be_empty
    expect(co_traitant_application.market_attribute_responses.reload).to be_empty
  end

  it 'destroys the typed responses of a co-traitant left without any lot' do
    co_traitant_application.lots = []

    described_class.call(grouping:)

    expect(co_traitant_application.market_attribute_responses.reload).to be_empty
  end

  it 'forgets the lots withdrawn from every member, whatever its status' do
    member = co_traitant_application.grouping_member
    member.update!(status: :to_complete, to_complete_reason: :lots_removed, withdrawn_lot_ids: [services_lot.id],
      lost_type_codes: ['services'])

    described_class.call(grouping:)

    expect(member.reload.withdrawn_lot_ids).to be_empty
    expect(member.lost_type_codes).to be_empty
  end

  it 'keeps the responses of the lot types still declared' do
    co_traitant_application.lots = [works_lot]

    described_class.call(grouping:)

    expect(co_traitant_application.market_attribute_responses.reload.map(&:market_attribute)).to contain_exactly(works_attribute)
  end
end
