# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Candidate::SaveCoTraitantLotSelection, type: :interactor do
  let(:public_market) { create(:public_market, :completed, :multi_type) }
  let(:works_lot) { public_market.lots.find_by!(name: 'Gros œuvre') }
  let(:other_works_lot) { public_market.lots.find_by!(name: 'Charpente') }
  let(:services_lot) { public_market.lots.find_by!(name: 'Prestations SI') }
  let(:mandataire_application) { create(:market_application, public_market:, application_mode: :groupement) }
  let(:grouping) { create(:grouping, public_market:, legal_type: :conjoint, mandataire_market_application: mandataire_application) }
  let(:market_application) { create(:market_application, public_market:, application_mode: :groupement) }
  let(:member) { market_application.grouping_member }

  before do
    allow(SiretValidator).to receive(:valid?).and_return(true)
    mandataire_application.update!(lot_ids: [works_lot.id, other_works_lot.id, services_lot.id])
    market_application.update!(lot_ids: [works_lot.id])
    create(:grouping_member, :co_traitant, grouping:, market_application:, status: :completed,
      invitation_token_created_at: Time.current)
  end

  def save(lots)
    described_class.call(market_application: market_application.reload, lot_ids: lots.map(&:id), access: build(:market_application_access))
  end

  context 'when the mandataire saves the lots on behalf of the co-traitant' do
    def save_as_mandataire(lots)
      described_class.call(market_application: market_application.reload, lot_ids: lots.map(&:id),
        access: build(:market_application_access, :delegated, market_application:))
    end

    it 'records the edit and schedules the notification of the co-traitant when the lots changed' do
      expect { save_as_mandataire([works_lot, other_works_lot]) }
        .to have_enqueued_job(NotifyCoTraitantOfMandataireEditJob).with(member.id)
      expect(member.reload.mandataire_edited_at).to be_present
    end

    it 'records nothing when the same lots are saved again' do
      expect { save_as_mandataire([works_lot]) }.not_to have_enqueued_job(NotifyCoTraitantOfMandataireEditJob)
      expect(member.reload.mandataire_edited_at).to be_nil
    end
  end

  it 'asks a completed co-traitant to complete its application when it takes a lot of a new typology' do
    save([works_lot, services_lot])

    expect(member.reload).to be_status_to_complete
  end

  it 'gives the co-traitant its status back, without anything to fill in, when it unchecks that lot' do
    save([works_lot, services_lot])
    save([works_lot])

    expect(member.reload).to be_status_completed
  end

  it 'keeps the co-traitant to complete while the new typology stays checked' do
    save([works_lot, services_lot])
    save([works_lot, other_works_lot, services_lot])

    expect(member.reload).to be_status_to_complete
  end

  it 'does not give back the completed status once the co-traitant started editing its form' do
    save([works_lot, services_lot])
    member.reload.mark_in_progress!

    save([works_lot])

    expect(member.reload).to be_status_in_progress
  end

  it 'keeps a co-traitant left without lot by the mandataire to complete until it transmits again' do
    member.mark_to_complete!(reason: :lots_removed)

    save([works_lot])

    expect(member.reload).to be_status_to_complete
  end

  it 'moves a co-traitant who has not transmitted yet to in progress' do
    member.update!(status: :to_prepare)

    save([works_lot, services_lot])

    expect(member.reload).to be_status_in_progress
  end

  context 'once the grouping is reopened after its submission' do
    before do
      grouping.update!(last_submitted_at: Time.current)
      member.update!(status: :transmitted, transmitted_at: grouping.last_submitted_at)
    end

    it 'moves a transmitted co-traitant who changes its lots to completed, so the change can be submitted' do
      save([works_lot, other_works_lot])

      expect(member.reload).to be_status_completed
    end

    it 'moves a transmitted co-traitant to completed when it comes back to a known typology with other lots' do
      save([works_lot, services_lot])
      save([other_works_lot])

      expect(member.reload).to be_status_completed
    end

    it 'keeps a transmitted co-traitant transmitted when its lots do not change' do
      save([works_lot])

      expect(member.reload).to be_status_transmitted
    end

    it 'gives a transmitted co-traitant its status back when it unchecks the lot of a new typology' do
      save([works_lot, services_lot])
      save([works_lot])

      expect(member.reload).to be_status_transmitted
    end

    it 'gives a transmitted co-traitant its status back when it comes back to its submitted lots' do
      save([works_lot, other_works_lot])
      save([works_lot])

      expect(member.reload).to be_status_transmitted
    end

    it 'keeps completed a co-traitant who edited its form, even when it comes back to its submitted lots' do
      member.mark_in_progress!
      member.mark_completed!

      save([works_lot, other_works_lot])
      save([works_lot])

      expect(member.reload).to be_status_completed
    end
  end

  it 'refuses the change once the grouping is submitted' do
    grouping.update!(submitted_at: Time.current, submission_mode: :partial)

    expect(save([works_lot, services_lot])).to be_failure
    expect(market_application.reload.lot_ids).to eq([works_lot.id])
  end
end
