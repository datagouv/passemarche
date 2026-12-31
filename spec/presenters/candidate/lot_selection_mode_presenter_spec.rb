# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Candidate::LotSelectionModePresenter do
  subject(:presenter) { described_class.new(market_application) }

  let(:editor) { create(:editor) }
  let(:public_market) { create(:public_market, :completed, editor:) }
  let(:siret) { '73282932000074' }
  let(:lot1) { create(:lot, public_market:) }
  let(:lot2) { create(:lot, public_market:) }

  before do
    allow(SiretValidator).to receive(:valid?).and_return(true)
    lot1
    lot2
  end

  describe '#requires_solo_and_groupement?' do
    context 'when a solo counterpart exists (mixte mode)' do
      let!(:solo_application) { create(:market_application, public_market:, siret:, application_mode: :solo) }
      let(:market_application) { create(:market_application, public_market:, siret:, application_mode: :groupement) }

      before { create(:grouping, public_market:, mandataire_market_application: market_application, mixte: true) }

      it 'returns true' do
        expect(presenter.requires_solo_and_groupement?).to be true
      end
    end

    context 'when the solo application was not chosen together with the grouping' do
      let!(:solo_application) { create(:market_application, public_market:, siret:, application_mode: :solo) }
      let(:market_application) { create(:market_application, public_market:, siret:, application_mode: :groupement) }

      before { create(:grouping, public_market:, mandataire_market_application: market_application) }

      it 'returns false' do
        expect(presenter.requires_solo_and_groupement?).to be false
      end
    end

    context 'when no solo counterpart exists (groupement only)' do
      let(:market_application) { create(:market_application, public_market:, siret:, application_mode: :groupement) }

      it 'returns false' do
        expect(presenter.requires_solo_and_groupement?).to be false
      end
    end
  end

  describe '#mode_for' do
    context 'in mixte mode' do
      let!(:solo_application) { create(:market_application, public_market:, siret:, application_mode: :solo) }
      let(:market_application) { create(:market_application, public_market:, siret:, application_mode: :groupement) }

      before { create(:grouping, public_market:, mandataire_market_application: market_application, mixte: true) }

      it 'defaults to groupement when no lot has been assigned yet' do
        expect(presenter.mode_for(lot1)).to eq('groupement')
        expect(presenter.mode_for(lot2)).to eq('groupement')
      end

      it 'returns solo for a lot assigned to the solo application' do
        solo_application.lots << lot1

        expect(presenter.mode_for(lot1)).to eq('solo')
      end

      it 'returns groupement for a lot assigned to the groupement application' do
        market_application.lots << lot1

        expect(presenter.mode_for(lot1)).to eq('groupement')
      end

      it 'returns none for a lot assigned to neither once a selection exists' do
        solo_application.lots << lot1

        expect(presenter.mode_for(lot2)).to eq('none')
      end
    end

    context 'in groupement-only mode' do
      let(:market_application) { create(:market_application, public_market:, siret:, application_mode: :groupement) }

      it 'defaults to groupement when no lot has been assigned yet' do
        expect(presenter.mode_for(lot1)).to eq('groupement')
      end

      it 'returns none for a lot left unassigned once a selection exists' do
        market_application.lots << lot1

        expect(presenter.mode_for(lot2)).to eq('none')
      end
    end
  end

  describe '#lots_by_type_sorted' do
    let(:market_application) { create(:market_application, public_market:, siret:, application_mode: :groupement) }

    it 'groups the public market lots by their effective market type' do
      grouped = presenter.lots_by_type_sorted

      expect(grouped.values.flatten).to contain_exactly(lot1, lot2)
    end
  end

  describe 'confirmation of a pending lots change' do
    let(:market_application) { create(:market_application, public_market:, siret:, application_mode: :groupement) }
    let(:grouping) do
      create(:grouping, public_market:, legal_type: :conjoint, mandataire_market_application: market_application)
    end
    let(:lots_change) { grouping.lots_change(groupement_lot_ids: [lot1.id]) }
    let(:submitted_lot_modes) { { lot1.id.to_s => 'groupement', lot2.id.to_s => 'none' } }

    before do
      market_application.lots = [lot1, lot2]
      co_traitant_application = create(:market_application, public_market:, siret: '80245139600027',
        application_mode: :groupement)
      co_traitant_application.lots = [lot2]
      create(:grouping_member, :co_traitant, grouping:, market_application: co_traitant_application,
        siret: co_traitant_application.siret, invitation_token_created_at: Time.current)
    end

    it 'has no pending confirmation by default' do
      expect(presenter.confirmation_pending?).to be false
    end

    context 'when a change waits for confirmation' do
      subject(:presenter) do
        described_class.new(market_application, submitted_lot_modes:, pending_lots_change: lots_change)
      end

      it 'is pending' do
        expect(presenter.confirmation_pending?).to be true
      end

      it 'explains the change with the paragraphs of its case' do
        expect(presenter.confirmation_paragraphs).to eq(I18n.t('candidate.lot_selection_modes.confirmation_modal.body.no_lot_left'))
        expect(presenter.confirmation_paragraphs.last).to eq('Les co-traitants concernés recevront un e-mail.')
      end

      it 'sends back the submitted selection along with the confirmation' do
        expect(presenter.confirmation_params).to eq(lot_modes: submitted_lot_modes, confirmed: 1)
      end

      it 'shows the submitted selection instead of the saved one' do
        expect(presenter.mode_for(lot1)).to eq('groupement')
        expect(presenter.mode_for(lot2)).to eq('none')
      end
    end
  end
end
