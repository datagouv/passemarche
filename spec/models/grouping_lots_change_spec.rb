# frozen_string_literal: true

require 'rails_helper'

RSpec.describe GroupingLotsChange do
  let(:public_market) { create(:public_market, :completed, :multi_type) }
  let(:works_lot) { public_market.lots.find_by!(name: 'Gros œuvre') }
  let(:other_works_lot) { public_market.lots.find_by!(name: 'Charpente') }
  let(:services_lot) { public_market.lots.find_by!(name: 'Prestations SI') }
  let(:legal_type) { :conjoint }
  let(:mandataire_application) { create(:market_application, public_market:, application_mode: :groupement) }
  let(:grouping) { create(:grouping, public_market:, legal_type:, mandataire_market_application: mandataire_application) }

  before do
    allow(SiretValidator).to receive(:valid?).and_return(true)
    mandataire_application.lots = [works_lot, other_works_lot, services_lot]
  end

  def invited_co_traitant(lots: [])
    application = create(:market_application, public_market:, application_mode: :groupement)
    application.lots = lots
    create(:grouping_member, :co_traitant, grouping:, market_application: application,
      invitation_token_created_at: Time.current, status: :completed)
  end

  def change_to(lots, solo_lots: [])
    grouping.lots_change(groupement_lot_ids: lots.map(&:id), solo_lot_ids: solo_lots.map(&:id))
  end

  describe '#lots_concerning' do
    it 'names the removed lots that the co-traitant had taken' do
      member = invited_co_traitant(lots: [works_lot, services_lot])

      expect(change_to([works_lot, other_works_lot]).lots_concerning(member)).to contain_exactly(services_lot)
    end

    it 'names the added lots to a co-traitant who loses none' do
      mandataire_application.lots = [works_lot]
      member = invited_co_traitant(lots: [works_lot])

      expect(change_to([works_lot, services_lot]).lots_concerning(member)).to contain_exactly(services_lot)
    end

    it 'names only the removed lot to a co-traitant left without lot while another lot is added' do
      mandataire_application.lots = [works_lot, services_lot]
      member = invited_co_traitant(lots: [services_lot])

      expect(change_to([works_lot, other_works_lot]).lots_concerning(member)).to contain_exactly(services_lot)
    end
  end

  describe '#impacts in a conjoint grouping' do
    it 'reports a simple removal when the co-traitant keeps lots of each typology' do
      member = invited_co_traitant(lots: [works_lot, other_works_lot])

      expect(change_to([works_lot, services_lot]).impacts).to eq(member => :lots_removed)
    end

    it 'reports a typology leaving when the co-traitant loses its last lot of a typology' do
      member = invited_co_traitant(lots: [works_lot, services_lot])

      expect(change_to([works_lot, other_works_lot]).impacts).to eq(member => :typology_removed)
    end

    it 'reports a co-traitant left without lot when its only lot is removed' do
      member = invited_co_traitant(lots: [services_lot])

      expect(change_to([works_lot, other_works_lot]).impacts).to eq(member => :no_lot_left)
    end

    it 'leaves out the co-traitants who did not take the removed lot' do
      invited_co_traitant(lots: [works_lot])

      expect(change_to([works_lot, other_works_lot]).impacts).to be_empty
    end

    it 'reports an added lot to every invited co-traitant, whatever their lots' do
      mandataire_application.lots = [works_lot]
      with_lots = invited_co_traitant(lots: [works_lot])
      without_lots = invited_co_traitant

      expect(change_to([works_lot, services_lot]).impacts).to eq(with_lots => :lot_added, without_lots => :lot_added)
    end

    it 'gives priority to the removal when lots are removed and added at once' do
      mandataire_application.lots = [works_lot, services_lot]
      member = invited_co_traitant(lots: [services_lot])

      expect(change_to([works_lot, other_works_lot]).impacts).to eq(member => :no_lot_left)
    end

    it 'ignores the co-traitants whose invitation has not been sent' do
      create(:grouping_member, :co_traitant, grouping:)

      expect(change_to([works_lot, other_works_lot]).impacts).to be_empty
    end
  end

  describe '#impacts in a solidaire grouping' do
    let(:legal_type) { :solidaire }

    it 'reports an added lot of a typology already in the grouping' do
      mandataire_application.lots = [works_lot]
      member = invited_co_traitant

      change = change_to([works_lot, other_works_lot])

      expect(change.impacts).to eq(member => :lot_added)
      expect(change.members_to_complete).to be_empty
    end

    it 'reports a new typology when the added lot brings one' do
      mandataire_application.lots = [works_lot]
      member = invited_co_traitant

      change = change_to([works_lot, services_lot])

      expect(change.impacts).to eq(member => :new_typology)
      expect(change.members_to_complete).to include(member)
    end

    it 'reports a simple removal when the only lot is replaced by another lot of the same typology' do
      mandataire_application.lots = [works_lot]
      member = invited_co_traitant

      change = change_to([other_works_lot])

      expect(change.impacts).to eq(member => :lots_removed)
      expect(change.members_to_complete).to be_empty
    end

    it 'reports a new typology when a lot is removed and a lot of a new typology added at once' do
      mandataire_application.lots = [works_lot, other_works_lot]
      member = invited_co_traitant

      change = change_to([works_lot, services_lot])

      expect(change.impacts).to eq(member => :new_typology)
      expect(change.modal_case).to eq(:new_typology)
      expect(change.members_to_complete).to include(member)
    end

    it 'applies a removal to every co-traitant, who all follow the lots of the grouping' do
      member = invited_co_traitant

      expect(change_to([works_lot, other_works_lot]).impacts).to eq(member => :typology_removed)
    end
  end

  describe '#confirmation_required?' do
    it 'is required when a removal touches a co-traitant' do
      invited_co_traitant(lots: [services_lot])

      expect(change_to([works_lot, other_works_lot])).to be_confirmation_required
    end

    it 'is not required for a lot nobody took' do
      invited_co_traitant(lots: [works_lot])

      expect(change_to([works_lot, other_works_lot])).not_to be_confirmation_required
    end

    it 'is not required for a lot added to a conjoint grouping' do
      mandataire_application.lots = [works_lot]
      invited_co_traitant(lots: [works_lot])

      expect(change_to([works_lot, services_lot])).not_to be_confirmation_required
    end

    context 'with a solidaire grouping' do
      let(:legal_type) { :solidaire }

      it 'is required for an added lot' do
        mandataire_application.lots = [works_lot]
        invited_co_traitant

        expect(change_to([works_lot, other_works_lot])).to be_confirmation_required
      end
    end

    it 'is not required before the invitations are sent' do
      application = create(:market_application, public_market:, application_mode: :groupement)
      application.lots = [services_lot]
      create(:grouping_member, :co_traitant, grouping:, market_application: application)

      expect(change_to([works_lot, other_works_lot])).not_to be_confirmation_required
    end
  end

  describe '#lots_concerning' do
    it 'names the removed lots the co-traitant had taken' do
      member = invited_co_traitant(lots: [works_lot, services_lot])

      expect(change_to([works_lot]).lots_concerning(member)).to contain_exactly(services_lot)
    end

    it 'names the added lots for an addition' do
      mandataire_application.lots = [works_lot]
      member = invited_co_traitant(lots: [works_lot])

      expect(change_to([works_lot, services_lot]).lots_concerning(member)).to contain_exactly(services_lot)
    end
  end

  describe '#members_to_complete' do
    it 'lists the started co-traitants left without lot' do
      member = invited_co_traitant(lots: [services_lot])
      invited_co_traitant(lots: [works_lot, services_lot])

      expect(change_to([works_lot, other_works_lot]).members_to_complete).to eq([member])
    end

    it 'leaves out a co-traitant who has not started yet' do
      invited_co_traitant(lots: [services_lot]).update!(status: :to_prepare)

      expect(change_to([works_lot, other_works_lot]).members_to_complete).to be_empty
    end

    context 'with a solidaire grouping' do
      let(:legal_type) { :solidaire }

      before { mandataire_application.lots = [works_lot] }

      it 'lists every started member, the mandataire included, when a new typology comes in' do
        grouping.mandataire_grouping_member.update!(status: :completed)
        member = invited_co_traitant

        expect(change_to([works_lot, services_lot]).members_to_complete)
          .to contain_exactly(member, grouping.mandataire_grouping_member)
      end

      it 'lists nobody when the added lot has a known typology' do
        invited_co_traitant

        expect(change_to([works_lot, other_works_lot]).members_to_complete).to be_empty
      end
    end
  end

  describe 'once the grouping was submitted and reopened' do
    before { grouping.update!(last_submitted_at: 1.day.ago) }

    it 'asks for a confirmation for a lot added to a conjoint grouping' do
      mandataire_application.lots = [works_lot]
      invited_co_traitant(lots: [works_lot])

      change = change_to([works_lot, services_lot])

      expect(change).to be_confirmation_required
      expect(change.modal_case).to eq(:after_submission_conjoint_addition)
    end

    it 'uses the after submission text for a removal' do
      invited_co_traitant(lots: [services_lot])

      expect(change_to([works_lot, other_works_lot]).modal_case).to eq(:after_submission_removal)
    end

    it 'reminds to submit again when lots switch to the solo application' do
      invited_co_traitant(lots: [services_lot])

      expect(change_to([works_lot, other_works_lot], solo_lots: [services_lot]).modal_case).to eq(:after_submission_removal)
    end

    context 'with a solidaire grouping' do
      let(:legal_type) { :solidaire }

      it 'uses the after submission text for a lot of a known typology' do
        mandataire_application.lots = [works_lot]
        invited_co_traitant

        expect(change_to([works_lot, other_works_lot]).modal_case).to eq(:after_submission_solidaire_addition)
      end
    end
  end

  describe '#modal_case' do
    it 'names a simple removal' do
      invited_co_traitant(lots: [works_lot, other_works_lot])

      expect(change_to([works_lot, services_lot]).modal_case).to eq(:lots_removed)
    end

    it 'names a typology leaving before a simple removal' do
      invited_co_traitant(lots: [works_lot, other_works_lot])
      invited_co_traitant(lots: [works_lot, services_lot])

      expect(change_to([works_lot, other_works_lot]).modal_case).to eq(:typology_removed)
    end

    it 'names a co-traitant left without lot first' do
      invited_co_traitant(lots: [works_lot, services_lot])
      invited_co_traitant(lots: [services_lot])

      expect(change_to([works_lot, other_works_lot]).modal_case).to eq(:no_lot_left)
    end

    it 'names a switch to solo when the removed lots go to the solo application' do
      invited_co_traitant(lots: [services_lot])

      expect(change_to([works_lot, other_works_lot], solo_lots: [services_lot]).modal_case).to eq(:switched_to_solo)
    end

    context 'with a solidaire grouping' do
      let(:legal_type) { :solidaire }

      before { mandataire_application.lots = [works_lot] }

      it 'names an added lot of a known typology' do
        invited_co_traitant

        expect(change_to([works_lot, other_works_lot]).modal_case).to eq(:lot_added)
      end

      it 'names an added lot of a new typology' do
        invited_co_traitant

        expect(change_to([works_lot, services_lot]).modal_case).to eq(:new_typology)
      end
    end
  end
end
