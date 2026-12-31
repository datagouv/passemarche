# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Candidate::SetLotSelectionModes, type: :interactor do
  let(:access) { build(:market_application_access) }

  let(:editor) { create(:editor) }
  let(:public_market) { create(:public_market, :completed, editor:) }
  let(:siret) { '73282932000074' }
  let(:lot1) { create(:lot, public_market:) }
  let(:lot2) { create(:lot, public_market:) }

  before do
    allow(SiretValidator).to receive(:valid?).and_return(true)
  end

  describe '.call' do
    context 'in mixte mode (solo and groupement counterpart exist)' do
      let!(:solo_application) { create(:market_application, public_market:, siret:, application_mode: :solo) }
      let!(:groupement_application) { create(:market_application, public_market:, siret:, application_mode: :groupement) }

      before { create(:grouping, public_market:, mandataire_market_application: groupement_application, mixte: true) }

      it 'assigns each lot to the matching application' do
        result = described_class.call(
          access:,
          market_application: solo_application,
          lot_modes: { lot1.id.to_s => 'solo', lot2.id.to_s => 'groupement' }
        )

        expect(result).to be_success
        expect(solo_application.reload.lots).to contain_exactly(lot1)
        expect(groupement_application.reload.lots).to contain_exactly(lot2)
      end

      it 'leaves a lot unassigned when its mode is none' do
        create(:lot, public_market:)

        result = described_class.call(
          access:,
          market_application: solo_application,
          lot_modes: { lot1.id.to_s => 'solo', lot2.id.to_s => 'groupement' }
        )

        expect(result).to be_success
        expect(solo_application.reload.lots + groupement_application.reload.lots).to contain_exactly(lot1, lot2)
      end

      it 'replaces the previous selection on resubmission' do
        solo_application.lots << lot1
        groupement_application.lots << lot2

        result = described_class.call(
          access:,
          market_application: solo_application,
          lot_modes: { lot1.id.to_s => 'groupement', lot2.id.to_s => 'solo' }
        )

        expect(result).to be_success
        expect(solo_application.reload.lots).to contain_exactly(lot2)
        expect(groupement_application.reload.lots).to contain_exactly(lot1)
      end

      it 'fails when no lot is set to solo' do
        result = described_class.call(
          access:,
          market_application: solo_application,
          lot_modes: { lot1.id.to_s => 'groupement', lot2.id.to_s => 'groupement' }
        )

        expect(result).to be_failure
        expect(result.errors[:base]).to be_present
      end

      it 'fails when no lot is set to groupement' do
        result = described_class.call(
          access:,
          market_application: solo_application,
          lot_modes: { lot1.id.to_s => 'solo', lot2.id.to_s => 'solo' }
        )

        expect(result).to be_failure
        expect(result.errors[:base]).to be_present
      end

      it 'does not change either application when validation fails' do
        solo_application.lots << lot1

        result = described_class.call(
          access:,
          market_application: solo_application,
          lot_modes: { lot1.id.to_s => 'solo', lot2.id.to_s => 'solo' }
        )

        expect(result).to be_failure
        expect(solo_application.reload.lots).to contain_exactly(lot1)
      end
    end

    context 'when the grouping was added independently of a solo application' do
      let!(:solo_application) { create(:market_application, public_market:, siret:, application_mode: :solo, lots: [lot1]) }
      let!(:groupement_application) { create(:market_application, public_market:, siret:, application_mode: :groupement) }

      before { create(:grouping, public_market:, mandataire_market_application: groupement_application) }

      it 'only sets the lots of the groupement application, leaving the solo one untouched' do
        result = described_class.call(
          access:,
          market_application: groupement_application,
          lot_modes: { lot1.id.to_s => 'groupement', lot2.id.to_s => 'groupement' }
        )

        expect(result).to be_success
        expect(groupement_application.reload.lots).to contain_exactly(lot1, lot2)
        expect(solo_application.reload.lots).to contain_exactly(lot1)
      end

      it 'refuses a lot sent in solo, since the solo application is not part of this choice' do
        groupement_application.lots << lot2

        result = described_class.call(
          access:,
          market_application: groupement_application,
          lot_modes: { lot1.id.to_s => 'groupement', lot2.id.to_s => 'solo' }
        )

        expect(result).to be_failure
        expect(groupement_application.reload.lots).to contain_exactly(lot2)
        expect(solo_application.reload.lots).to contain_exactly(lot1)
      end
    end

    context 'locking to prevent concurrent lot selection updates' do
      let!(:groupement_application) { create(:market_application, public_market:, siret:, application_mode: :groupement) }

      it 'locks the groupement application before reading its current lots' do
        expect(groupement_application).to receive(:lock!).ordered.and_call_original
        expect(groupement_application).to receive(:lot_ids).at_least(:once).ordered.and_call_original

        result = described_class.call(
          access:,
          market_application: groupement_application,
          lot_modes: { lot1.id.to_s => 'groupement', lot2.id.to_s => 'none' }
        )

        expect(result).to be_success
      end
    end

    context 'in groupement-only mode (no solo counterpart)' do
      let!(:groupement_application) { create(:market_application, public_market:, siret:, application_mode: :groupement) }

      it 'assigns lots set to groupement and succeeds' do
        result = described_class.call(
          access:,
          market_application: groupement_application,
          lot_modes: { lot1.id.to_s => 'groupement', lot2.id.to_s => 'none' }
        )

        expect(result).to be_success
        expect(groupement_application.reload.lots).to contain_exactly(lot1)
      end

      it 'fails when no lot is set to groupement' do
        result = described_class.call(
          access:,
          market_application: groupement_application,
          lot_modes: { lot1.id.to_s => 'none', lot2.id.to_s => 'none' }
        )

        expect(result).to be_failure
        expect(result.errors[:base]).to be_present
      end
    end

    context 'when a co-traitant has declared the lot being removed' do
      let!(:groupement_application) { create(:market_application, public_market:, siret:, application_mode: :groupement) }
      let(:grouping) { create(:grouping, public_market:, mandataire_market_application: groupement_application) }
      let(:co_traitant_application) do
        create(:market_application, public_market:, siret: '80245139600027', application_mode: :groupement)
      end

      before do
        allow(SiretValidator).to receive(:valid?).and_return(true)
        groupement_application.lots << [lot1, lot2]
        co_traitant_application.lots << lot1
        create(:grouping_member, :co_traitant, grouping:, market_application: co_traitant_application,
          siret: co_traitant_application.siret)
      end

      it 'removes the lot from the co-traitant application when unselected' do
        result = described_class.call(
          access:,
          market_application: groupement_application,
          lot_modes: { lot1.id.to_s => 'none', lot2.id.to_s => 'groupement' }
        )

        expect(result).to be_success
        expect(co_traitant_application.reload.lots).to be_empty
      end

      it 'leaves the co-traitant application untouched when the lot stays in groupement mode' do
        result = described_class.call(
          access:,
          market_application: groupement_application,
          lot_modes: { lot1.id.to_s => 'groupement', lot2.id.to_s => 'groupement' }
        )

        expect(result).to be_success
        expect(co_traitant_application.reload.lots).to contain_exactly(lot1)
      end

      context 'when the co-traitant has been invited and transmitted its part' do
        let(:member) { co_traitant_application.grouping_member }

        before do
          co_traitant_application.complete!
          member.update!(status: :completed, invitation_token_created_at: Time.current)
        end

        it 'removes the lot and asks the co-traitant left without lot to complete its application' do
          result = described_class.call(
            access:,
            market_application: groupement_application, confirmed: true,
            lot_modes: { lot1.id.to_s => 'none', lot2.id.to_s => 'groupement' }
          )

          expect(result).to be_success
          expect(co_traitant_application.reload.lots).to be_empty
          expect(member.reload).to be_status_to_complete
        end

        it 'keeps the status of a co-traitant who keeps lots' do
          co_traitant_application.lots << lot2

          described_class.call(
            access:,
            market_application: groupement_application, confirmed: true,
            lot_modes: { lot1.id.to_s => 'none', lot2.id.to_s => 'groupement' }
          )

          expect(co_traitant_application.reload.lots).to contain_exactly(lot2)
          expect(member.reload).to be_status_completed
        end

        it 'keeps the status of a co-traitant who has not started yet' do
          member.update!(status: :to_prepare)

          described_class.call(
            access:,
            market_application: groupement_application, confirmed: true,
            lot_modes: { lot1.id.to_s => 'none', lot2.id.to_s => 'groupement' }
          )

          expect(member.reload).to be_status_to_prepare
        end

        it 'asks for a confirmation without changing anything' do
          result = described_class.call(
            access:,
            market_application: groupement_application,
            lot_modes: { lot1.id.to_s => 'none', lot2.id.to_s => 'groupement' }
          )

          expect(result).to be_failure
          expect(result.confirmation_required).to be true
          expect(result.lots_change.modal_case).to eq(:no_lot_left)
          expect(co_traitant_application.reload.lots).to contain_exactly(lot1)
          expect(member.reload).to be_status_completed
        end

        it 'leaves the mandataire status untouched while the confirmation is pending' do
          grouping.mandataire_grouping_member.update!(status: :completed)

          described_class.call(
            access:,
            market_application: groupement_application,
            lot_modes: { lot1.id.to_s => 'none', lot2.id.to_s => 'groupement' }
          )

          expect(grouping.mandataire_grouping_member.reload).to be_status_completed
        end

        it 'exposes the change for the confirmation and the emails' do
          result = described_class.call(
            access:,
            market_application: groupement_application, confirmed: true,
            lot_modes: { lot1.id.to_s => 'none', lot2.id.to_s => 'groupement' }
          )

          expect(result.lots_change.lots_concerning(member)).to contain_exactly(lot1)
          expect(result.lots_change.impacts.transform_keys(&:id)).to eq(member.id => :no_lot_left)
        end
      end
    end

    context 'when a solidaire grouping receives a lot of a new typology' do
      let(:public_market) { create(:public_market, :completed, :multi_type, editor:) }
      let(:works_lot) { public_market.lots.find_by!(name: 'Gros œuvre') }
      let(:services_lot) { public_market.lots.find_by!(name: 'Prestations SI') }
      let!(:groupement_application) { create(:market_application, public_market:, siret:, application_mode: :groupement) }
      let(:grouping) do
        create(:grouping, public_market:, mandataire_market_application: groupement_application, legal_type: :solidaire)
      end
      let!(:completed_member) do
        create(:grouping_member, :co_traitant, grouping:, status: :completed, invitation_token_created_at: Time.current)
      end
      let!(:invited_member) do
        create(:grouping_member, :co_traitant, grouping:, invitation_token_created_at: Time.current)
      end

      before do
        groupement_application.lots << works_lot
        grouping.mandataire_grouping_member.update!(status: :completed)
      end

      it 'asks every started member to complete its application, the mandataire included' do
        described_class.call(
          access:,
          market_application: groupement_application, confirmed: true,
          lot_modes: { works_lot.id.to_s => 'groupement', services_lot.id.to_s => 'groupement' }
        )

        expect(completed_member.reload).to be_status_to_complete
        expect(grouping.mandataire_grouping_member.reload).to be_status_to_complete
        expect(invited_member.reload).to be_status_invited
      end

      it 'leaves a mandataire who has not started yet to prepare' do
        grouping.mandataire_grouping_member.update!(status: :to_prepare)

        described_class.call(
          access:,
          market_application: groupement_application, confirmed: true,
          lot_modes: { works_lot.id.to_s => 'groupement', services_lot.id.to_s => 'groupement' }
        )

        expect(grouping.mandataire_grouping_member.reload).to be_status_to_prepare
        expect(completed_member.reload).to be_status_to_complete
      end
    end

    context 'when the lots were sent by the platform' do
      let!(:solo_application) { create(:market_application, public_market:, siret:, application_mode: :solo) }
      let!(:groupement_application) do
        create(:market_application, public_market:, siret:, application_mode: :groupement, lots_locked: true)
      end

      before do
        create(:grouping, public_market:, mandataire_market_application: groupement_application, mixte: true)
        solo_application.lots << lot1
        groupement_application.lots << lot2
      end

      it 'lets the mandataire switch a lot between solo and groupement' do
        result = described_class.call(
          access:,
          market_application: groupement_application,
          lot_modes: { lot1.id.to_s => 'groupement', lot2.id.to_s => 'solo' }
        )

        expect(result).to be_success
        expect(groupement_application.reload.lots).to contain_exactly(lot1)
      end

      it 'refuses to remove a lot' do
        groupement_application.lots << (lot3 = create(:lot, public_market:))

        result = described_class.call(
          access:,
          market_application: groupement_application,
          lot_modes: { lot1.id.to_s => 'solo', lot2.id.to_s => 'groupement', lot3.id.to_s => 'none' }
        )

        expect(result).to be_failure
        expect(result.errors[:base]).to eq([I18n.t('candidate.validations.platform_lots_locked')])
      end

      it 'refuses to add a lot' do
        lot3 = create(:lot, public_market:)

        result = described_class.call(
          access:,
          market_application: groupement_application,
          lot_modes: { lot1.id.to_s => 'solo', lot2.id.to_s => 'groupement', lot3.id.to_s => 'groupement' }
        )

        expect(result).to be_failure
        expect(groupement_application.reload.lots).to contain_exactly(lot2)
      end

      context 'when the platform lock was kept on the solo application, as in mixte' do
        before do
          groupement_application.update!(lots_locked: false)
          solo_application.update!(lots_locked: true)
        end

        it 'refuses to add a lot in solo' do
          lot3 = create(:lot, public_market:)

          result = described_class.call(
            access:,
            market_application: groupement_application,
            lot_modes: { lot1.id.to_s => 'solo', lot2.id.to_s => 'groupement', lot3.id.to_s => 'solo' }
          )

          expect(result.errors[:base]).to eq([I18n.t('candidate.validations.platform_lots_locked')])
          expect(solo_application.reload.lots).to contain_exactly(lot1)
        end
      end
    end

    context 'when called on a solo application with no groupement counterpart' do
      let!(:solo_application) { create(:market_application, public_market:, siret:, application_mode: :solo) }

      it 'fails instead of raising' do
        result = described_class.call(
          access:,
          market_application: solo_application,
          lot_modes: { lot1.id.to_s => 'groupement' }
        )

        expect(result).to be_failure
        expect(result.errors[:base]).to be_present
      end
    end

    context 'with an unknown lot id' do
      let!(:groupement_application) { create(:market_application, public_market:, siret:, application_mode: :groupement) }

      it 'fails' do
        other_market_lot = create(:lot)

        result = described_class.call(
          access:,
          market_application: groupement_application,
          lot_modes: { other_market_lot.id.to_s => 'groupement' }
        )

        expect(result).to be_failure
        expect(result.errors[:lot_ids]).to be_present
      end
    end

    context 'when the mandataire has not started its part yet' do
      let!(:groupement_application) { create(:market_application, public_market:, siret:, application_mode: :groupement) }
      let(:grouping) { create(:grouping, public_market:, mandataire_market_application: groupement_application, mixte: true) }

      before { grouping.mandataire_grouping_member.update!(status: :to_prepare) }

      it 'keeps the mandataire to prepare when the lots are chosen' do
        result = described_class.call(
          access:,
          market_application: groupement_application,
          lot_modes: { lot1.id.to_s => 'groupement', lot2.id.to_s => 'groupement' }
        )

        expect(result).to be_success
        expect(grouping.mandataire_grouping_member.reload).to be_status_to_prepare
      end

      it 'keeps the mandataire to prepare when the lots are chosen from its solo application' do
        solo_application = create(:market_application, public_market:, siret:, application_mode: :solo)

        result = described_class.call(
          access:,
          market_application: solo_application,
          lot_modes: { lot1.id.to_s => 'solo', lot2.id.to_s => 'groupement' }
        )

        expect(result).to be_success
        expect(grouping.mandataire_grouping_member.reload).to be_status_to_prepare
      end
    end

    context 'when the mandataire has already transmitted its part' do
      let!(:groupement_application) { create(:market_application, public_market:, siret:, application_mode: :groupement) }
      let(:grouping) { create(:grouping, public_market:, mandataire_market_application: groupement_application) }

      before do
        groupement_application.lots << lot1
        groupement_application.complete!
        grouping.mandataire_grouping_member.mark_completed!
      end

      it 'moves the mandataire back to in progress when the lots change' do
        result = described_class.call(
          access:,
          market_application: groupement_application,
          lot_modes: { lot1.id.to_s => 'groupement', lot2.id.to_s => 'groupement' }
        )

        expect(result).to be_success
        expect(grouping.mandataire_grouping_member.reload).to be_status_in_progress
      end

      it 'refuses the change once the grouping has been submitted' do
        grouping.update!(submitted_at: Time.current, submission_mode: :partial)

        result = described_class.call(
          access:,
          market_application: groupement_application,
          lot_modes: { lot1.id.to_s => 'none', lot2.id.to_s => 'groupement' }
        )

        expect(result).to be_failure
        expect(result.errors[:base]).to eq([I18n.t('candidate.market_applications.grouping_locked_error')])
        expect(groupement_application.reload.lots).to contain_exactly(lot1)
        expect(grouping.mandataire_grouping_member.reload).to be_status_completed
      end
    end

    context 'when the mandataire removes the lot of a new typology a co-traitant had just chosen' do
      let(:public_market) { create(:public_market, :completed, :multi_type, editor:) }
      let(:works_lot) { public_market.lots.find_by!(name: 'Gros œuvre') }
      let(:services_lot) { public_market.lots.find_by!(name: 'Prestations SI') }
      let!(:groupement_application) { create(:market_application, public_market:, siret:, application_mode: :groupement) }
      let(:grouping) do
        create(:grouping, public_market:, mandataire_market_application: groupement_application, legal_type: :conjoint)
      end
      let(:co_traitant_application) do
        create(:market_application, public_market:, siret: '80245139600027', application_mode: :groupement)
      end
      let!(:member) do
        create(:grouping_member, :co_traitant, grouping:, market_application: co_traitant_application,
          siret: co_traitant_application.siret, invitation_token_created_at: 1.day.ago, status: :to_complete,
          to_complete_reason: :lot_added, status_before_to_complete: 'completed', type_codes_before_to_complete: ['works'])
      end

      before do
        groupement_application.lots << [works_lot, services_lot]
        co_traitant_application.lots << [works_lot, services_lot]
      end

      it 'gives the co-traitant back the status it had before choosing that lot' do
        described_class.call(
          access:,
          market_application: groupement_application, confirmed: true,
          lot_modes: { works_lot.id.to_s => 'groupement', services_lot.id.to_s => 'none' }
        )

        expect(member.reload).to be_status_completed
      end
    end

    context 'when the mandataire puts back a lot it had withdrawn from a co-traitant' do
      let(:public_market) { create(:public_market, :completed, :multi_type, editor:) }
      let(:works_lot) { public_market.lots.find_by!(name: 'Gros œuvre') }
      let(:services_lot) { public_market.lots.find_by!(name: 'Prestations SI') }
      let!(:groupement_application) { create(:market_application, public_market:, siret:, application_mode: :groupement) }
      let(:grouping) do
        create(:grouping, public_market:, mandataire_market_application: groupement_application, legal_type: :conjoint)
      end
      let(:co_traitant_application) do
        create(:market_application, public_market:, siret: '80245139600027', application_mode: :groupement)
      end
      let!(:member) do
        create(:grouping_member, :co_traitant, grouping:, market_application: co_traitant_application,
          siret: co_traitant_application.siret, invitation_token_created_at: 1.day.ago, status: :completed)
      end

      def select_lots(modes)
        described_class.call(market_application: groupement_application, confirmed: true, access:,
          lot_modes: modes.transform_keys { |lot| lot.id.to_s })
      end

      before { groupement_application.lots << [works_lot, services_lot] }

      context 'when the co-traitant kept other lots' do
        before do
          co_traitant_application.lots << [works_lot, services_lot]
          select_lots(works_lot => 'groupement', services_lot => 'none')
        end

        it 'gives the lot back to the co-traitant and ends the truncation' do
          select_lots(works_lot => 'groupement', services_lot => 'groupement')

          expect(co_traitant_application.reload.lots).to contain_exactly(works_lot, services_lot)
          expect(member.reload.lost_type_codes).to be_empty
          expect(member.lots_removed_at).to be_nil
        end

        it 'leaves the status of the co-traitant unchanged' do
          select_lots(works_lot => 'groupement', services_lot => 'groupement')

          expect(member.reload).to be_status_completed
        end
      end

      context 'when the lot given back is of a type the co-traitant still has' do
        let(:framing_lot) { public_market.lots.find_by!(name: 'Charpente') }

        before do
          groupement_application.lots << framing_lot
          co_traitant_application.lots << [works_lot, framing_lot]
          select_lots(works_lot => 'groupement', services_lot => 'groupement', framing_lot => 'none')
        end

        it 'leaves the status of the co-traitant unchanged' do
          select_lots(works_lot => 'groupement', services_lot => 'groupement', framing_lot => 'groupement')

          expect(co_traitant_application.reload.lots).to contain_exactly(works_lot, framing_lot)
          expect(member.reload).to be_status_completed
        end
      end

      context 'when the co-traitant had no lot left' do
        before do
          co_traitant_application.lots << services_lot
          select_lots(works_lot => 'groupement', services_lot => 'none')
        end

        it 'gives the lot back but keeps the co-traitant to complete until it transmits again' do
          expect(member.reload).to be_status_to_complete

          select_lots(works_lot => 'groupement', services_lot => 'groupement')

          expect(co_traitant_application.reload.lots).to contain_exactly(services_lot)
          expect(member.reload).to be_status_to_complete
          expect(member).to be_to_complete_reason_lots_removed
        end

        it 'keeps the co-traitant to complete when it already chose other lots meanwhile' do
          Candidate::SaveCoTraitantLotSelection.call(market_application: co_traitant_application.reload, lot_ids: [works_lot.id], access:)

          select_lots(works_lot => 'groupement', services_lot => 'groupement')

          expect(co_traitant_application.reload.lots).to contain_exactly(works_lot, services_lot)
          expect(member.reload).to be_status_to_complete
        end

        it 'keeps the co-traitant to complete after the lot is withdrawn and given back twice' do
          Candidate::SaveCoTraitantLotSelection.call(market_application: co_traitant_application.reload, lot_ids: [works_lot.id], access:)
          select_lots(works_lot => 'groupement', services_lot => 'groupement')
          select_lots(works_lot => 'groupement', services_lot => 'none')

          select_lots(works_lot => 'groupement', services_lot => 'groupement')

          expect(member.reload).to be_status_to_complete
        end
      end

      context 'when the co-traitant had transmitted its only lot' do
        before do
          member.update!(status: :transmitted, transmitted_at: 1.day.ago)
          co_traitant_application.lots << services_lot
          select_lots(works_lot => 'groupement', services_lot => 'none')
        end

        it 'gives the lot back but keeps the co-traitant to complete until it transmits again' do
          select_lots(works_lot => 'groupement', services_lot => 'groupement')

          expect(co_traitant_application.reload.lots).to contain_exactly(services_lot)
          expect(member.reload).to be_status_to_complete
        end
      end

      context 'when the co-traitant completed other lots after the withdrawal' do
        before do
          co_traitant_application.lots << services_lot
          select_lots(works_lot => 'groupement', services_lot => 'none')
          Candidate::SaveCoTraitantLotSelection.call(market_application: co_traitant_application.reload, lot_ids: [works_lot.id], access:)
          member.reload.mark_completed!
        end

        it 'leaves the co-traitant completed since it had already answered for the lot type it gets back' do
          select_lots(works_lot => 'groupement', services_lot => 'groupement')

          expect(co_traitant_application.reload.lots).to contain_exactly(works_lot, services_lot)
          expect(member.reload).to be_status_completed
        end
      end

      it 'does not give a co-traitant a lot it never had' do
        co_traitant_application.lots << works_lot
        select_lots(works_lot => 'groupement', services_lot => 'none')

        select_lots(works_lot => 'groupement', services_lot => 'groupement')

        expect(co_traitant_application.reload.lots).to contain_exactly(works_lot)
      end
    end

    context 'when a lot type leaves the groupement' do
      let(:public_market) { create(:public_market, :completed, :multi_type, editor:) }
      let(:works_lot) { public_market.lots.find_by!(name: 'Gros œuvre') }
      let(:services_lot) { public_market.lots.find_by!(name: 'Prestations SI') }
      let(:works_attribute) do
        create(:market_attribute, public_markets: [public_market], market_types: [MarketType.find_by!(code: 'works')])
      end
      let!(:groupement_application) { create(:market_application, public_market:, siret:, application_mode: :groupement) }
      let(:grouping) do
        create(:grouping, public_market:, mandataire_market_application: groupement_application, legal_type: :solidaire)
      end
      let(:co_traitant_application) do
        create(:market_application, public_market:, siret: '80245139600027', application_mode: :groupement)
      end

      before do
        groupement_application.lots << [works_lot, services_lot]
        create(:grouping_member, :co_traitant, grouping:, market_application: co_traitant_application,
          siret: co_traitant_application.siret)
        [groupement_application, co_traitant_application].each do |application|
          MarketAttributeResponse.build_for_attribute(works_attribute, market_application: application).save!
        end
      end

      it 'keeps the responses to the pieces of that type until the grouping is submitted' do
        result = described_class.call(
          access:,
          market_application: groupement_application,
          lot_modes: { works_lot.id.to_s => 'none', services_lot.id.to_s => 'groupement' }
        )

        expect(result).to be_success
        expect(groupement_application.market_attribute_responses.reload.map(&:market_attribute)).to contain_exactly(works_attribute)
        expect(co_traitant_application.market_attribute_responses.reload.map(&:market_attribute)).to contain_exactly(works_attribute)
      end

      it 'hides the responses to the pieces of that type while they are kept' do
        described_class.call(
          access:,
          market_application: groupement_application,
          lot_modes: { works_lot.id.to_s => 'none', services_lot.id.to_s => 'groupement' }
        )

        expect(co_traitant_application.reload.applicable_market_attribute_responses).to be_empty
      end

      it 'brings the responses back when the lot is put back before the submission' do
        described_class.call(
          access:,
          market_application: groupement_application,
          lot_modes: { works_lot.id.to_s => 'none', services_lot.id.to_s => 'groupement' }
        )
        described_class.call(
          access:,
          market_application: groupement_application,
          lot_modes: { works_lot.id.to_s => 'groupement', services_lot.id.to_s => 'groupement' }
        )

        expect(co_traitant_application.reload.applicable_market_attribute_responses.map(&:market_attribute))
          .to contain_exactly(works_attribute)
      end

      it 'keeps the responses when the lot type stays in the groupement' do
        described_class.call(
          access:,
          market_application: groupement_application,
          lot_modes: { works_lot.id.to_s => 'groupement', services_lot.id.to_s => 'none' }
        )

        expect(co_traitant_application.market_attribute_responses.reload.map(&:market_attribute))
          .to contain_exactly(works_attribute)
      end
    end
  end
end
