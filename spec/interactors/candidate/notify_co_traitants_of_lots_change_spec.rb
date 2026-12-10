# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Candidate::NotifyCoTraitantsOfLotsChange, type: :interactor do
  let(:public_market) { create(:public_market, :completed) }
  let(:removed_lot) { create(:lot, public_market:) }
  let(:kept_lot) { create(:lot, public_market:) }
  let(:added_lot) { create(:lot, public_market:) }
  let(:mandataire_application) { create(:market_application, public_market:, application_mode: :groupement) }
  let(:grouping) do
    create(:grouping, public_market:, legal_type: :conjoint, mandataire_market_application: mandataire_application)
  end
  let(:touched_member) { invited_co_traitant(siret: '80245139600027', lots: [removed_lot]) }
  let(:untouched_member) { invited_co_traitant(siret: '41816609600069', lots: [kept_lot]) }

  before do
    allow(SiretValidator).to receive(:valid?).and_return(true)
    mandataire_application.lots = [removed_lot, kept_lot]
    touched_member
    untouched_member
  end

  def invited_co_traitant(siret:, lots:)
    application = create(:market_application, public_market:, siret:, application_mode: :groupement)
    application.lots = lots
    create(:grouping_member, :co_traitant, grouping:, market_application: application, siret:,
      invitation_token_created_at: Time.current)
  end

  def notify(groupement_lots)
    described_class.call(lots_change: grouping.lots_change(groupement_lot_ids: groupement_lots.map(&:id)))
  end

  it 'sends one email to each co-traitant touched by the change, naming its lots' do
    expect { notify([kept_lot]) }
      .to have_enqueued_mail(GroupingLotsChangeMailer, :changed).with(touched_member, 'no_lot_left', [removed_lot.id]).once
  end

  it 'leaves out the co-traitants the change does not touch' do
    expect { notify([kept_lot]) }
      .not_to have_enqueued_mail(GroupingLotsChangeMailer, :changed).with(untouched_member, anything, anything)
  end

  it 'names the removed lot to the co-traitant who loses it and the added lot to the others' do
    expect { notify([kept_lot, added_lot]) }
      .to have_enqueued_mail(GroupingLotsChangeMailer, :changed).with(touched_member, 'no_lot_left', [removed_lot.id])
      .and have_enqueued_mail(GroupingLotsChangeMailer, :changed).with(untouched_member, 'lot_added', [added_lot.id])
  end

  it 'sends nothing without change' do
    expect { described_class.call(lots_change: nil) }.not_to have_enqueued_mail(GroupingLotsChangeMailer, :changed)
  end
end
