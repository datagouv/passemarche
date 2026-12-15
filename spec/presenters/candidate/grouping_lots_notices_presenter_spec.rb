# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Candidate::GroupingLotsNoticesPresenter do
  subject(:notices) { described_class.new(grouping.reload) }

  before { allow(SiretValidator).to receive(:valid?).and_return(true) }

  let(:public_market) { create(:public_market, :completed, :multi_type) }
  let(:works_lot) { public_market.lots.find_by!(name: 'Gros œuvre') }
  let(:other_works_lot) { public_market.lots.find_by!(name: 'Charpente') }
  let(:services_lot) { public_market.lots.find_by!(name: 'Prestations SI') }
  let(:legal_type) { :conjoint }
  let(:mandataire_application) { create(:market_application, public_market:, application_mode: :groupement) }
  let(:grouping) { create(:grouping, public_market:, legal_type:, mandataire_market_application: mandataire_application) }
  let(:co_traitant_application) { create(:market_application, public_market:, application_mode: :groupement) }
  let!(:member) do
    create(:grouping_member, :co_traitant, grouping:, market_application: co_traitant_application, status: :completed,
      invitation_token_created_at: 1.day.ago)
  end

  before do
    travel_to(2.days.ago) do
      mandataire_application.update!(lot_ids: [works_lot.id, other_works_lot.id])
      co_traitant_application.update!(lot_ids: [works_lot.id, other_works_lot.id])
    end
  end

  def change_lots(groupement_lot_ids)
    Candidate::SetLotSelectionModes.call(
      access: build(:market_application_access),
      market_application: mandataire_application, confirmed: true,
      lot_modes: public_market.lots.to_h { |lot| [lot.id.to_s, groupement_lot_ids.include?(lot.id) ? 'groupement' : 'none'] }
    )
  end

  context 'without change since the invitations' do
    it 'has nothing to say' do
      expect(notices.changed_at_for(member)).to be_nil
      expect(notices.alerts_for(member)).to be_empty
      expect(notices.status_reason(member)).to be_nil
    end
  end

  context 'when a lot is removed and the co-traitant keeps lots' do
    before { change_lots([works_lot.id]) }

    it 'dates the change that concerned the co-traitant' do
      expect(notices.changed_at_for(member.reload)).to be_within(1.minute).of(Time.current)
    end

    it 'flags the declared lots of the co-traitant as modified' do
      expect(notices.lots_modified?(member.reload)).to be true
    end

    it 'tags the removed lot and keeps it in the lots table' do
      expect(notices.removed_lots_for(member)).to eq([other_works_lot])
      expect(notices.lot_tag_for(member, other_works_lot)).to eq(:removed)
      expect(notices.lot_tag_for(member, works_lot)).to be_nil
    end
  end

  context 'when the only lots of the co-traitant are removed' do
    before do
      mandataire_application.update!(lot_ids: [works_lot.id, other_works_lot.id, services_lot.id])
      co_traitant_application.update!(lot_ids: [works_lot.id])
      change_lots([other_works_lot.id, services_lot.id])
    end

    it 'gives the dated reason of the status' do
      expect(notices.status_reason(member.reload)).to eq("Lots retirés le #{I18n.l(Date.current, format: :day_month)}.")
    end

    it 'alerts the co-traitant it has no lot left' do
      expect(notices.alerts_for(member.reload)).to eq([:no_lot_left])
    end

    it 'keeps alerting the co-traitant once it saved a step without choosing a lot' do
      member.reload.status_in_progress!

      expect(notices.alerts_for(member)).to eq([:no_lot_left])
    end

    it 'keeps the reason of the removal once the co-traitant chose another lot' do
      co_traitant_application.update!(lot_ids: [other_works_lot.id])

      expect(notices.status_reason(member.reload)).to eq("Lots retirés le #{I18n.l(Date.current, format: :day_month)}.")
    end
  end

  context 'when a typology leaves the application of the co-traitant' do
    let(:services_attribute) do
      create(:market_attribute, public_markets: [public_market], market_types: [MarketType.find_by!(code: 'services')])
    end

    before do
      travel_to(2.days.ago) do
        mandataire_application.update!(lot_ids: [works_lot.id, services_lot.id])
        co_traitant_application.update!(lot_ids: [works_lot.id, services_lot.id])
      end
      MarketAttributeResponse.build_for_attribute(services_attribute, market_application: co_traitant_application).save!
      change_lots([works_lot.id])
    end

    it 'alerts the co-traitant its application is truncated' do
      expect(notices.alerts_for(member.reload)).to eq([:truncated])
      expect(notices.truncated_type_codes(member)).to eq(['services'])
    end
  end

  context 'when the co-traitant deselects a typology the groupement still covers' do
    let(:services_attribute) do
      create(:market_attribute, public_markets: [public_market], market_types: [MarketType.find_by!(code: 'services')])
    end

    before do
      travel_to(2.days.ago) do
        mandataire_application.update!(lot_ids: [works_lot.id, services_lot.id])
        co_traitant_application.update!(lot_ids: [works_lot.id, services_lot.id])
      end
      MarketAttributeResponse.build_for_attribute(services_attribute, market_application: co_traitant_application).save!
      co_traitant_application.update!(lot_ids: [works_lot.id])
    end

    it 'does not say the mandataire removed a lot' do
      expect(notices.alerts_for(member.reload)).not_to include(:truncated)
    end
  end

  context 'when a co-traitant is invited after a change of the lots' do
    let(:late_application) { create(:market_application, public_market:, siret: '80245139600027', application_mode: :groupement) }
    let(:late_member) do
      create(:grouping_member, :co_traitant, grouping:, market_application: late_application, siret: late_application.siret,
        invitation_token_created_at: Time.current)
    end

    before do
      travel_to(12.hours.ago) { change_lots([works_lot.id, services_lot.id]) }
      late_member
    end

    it 'does not show it the changes made before its invitation' do
      expect(notices.removed_lots_for(late_member)).to be_empty
      expect(notices.lot_tag_for(late_member, services_lot)).to be_nil
      expect(notices.lot_tag_for(member, services_lot)).to eq(:added)
    end
  end

  context 'when a solidaire grouping replaces its lots by a lot of another typology' do
    let(:legal_type) { :solidaire }

    before do
      works_attribute = create(:market_attribute, public_markets: [public_market],
        market_types: [MarketType.find_by!(code: 'works')])
      MarketAttributeResponse.build_for_attribute(works_attribute, market_application: co_traitant_application).save!
      change_lots([services_lot.id])
    end

    it 'warns the co-traitant that its answers of the removed typology will be dropped' do
      expect(notices.alerts_for(member.reload)).to include(:new_typology, :truncated)
      expect(notices.truncated_typologies(member)).to eq('travaux')
    end
  end

  context 'when a lot is added to a conjoint grouping' do
    before { change_lots([works_lot.id, other_works_lot.id, services_lot.id]) }

    it 'tags the added lot and proposes it as new to the co-traitant' do
      expect(notices.lot_tag_for(member, services_lot)).to eq(:added)
      expect(notices.new_lot_ids_for(member)).to eq([services_lot.id])
      expect(notices.alerts_for(member)).to eq([:lot_added])
    end

    it 'flags the added lot of a typology the completed co-traitant does not carry yet' do
      expect(notices.new_typology_lot_ids_for(member.reload)).to eq([services_lot.id])
    end

    it 'explains the status of a co-traitant who took a lot of a new typology by the added lot' do
      member.reload.follow_own_lots_change!(type_codes_before: ['works'], type_codes_after: %w[works services])

      expect(notices.status_reason(member)).to eq("Lot ajouté le #{I18n.l(Date.current, format: :day_month)}.")
    end

    it 'stops proposing it as new once the co-traitant validated its selection' do
      member.update!(lots_reviewed_at: 1.minute.from_now)

      expect(notices.new_lot_ids_for(member)).to be_empty
    end
  end

  context 'when a lot of a new typology is added to a solidaire grouping' do
    let(:legal_type) { :solidaire }

    before { change_lots([works_lot.id, other_works_lot.id, services_lot.id]) }

    it 'asks the co-traitant for additional information' do
      expect(notices.alerts_for(member.reload)).to eq([:new_typology])
      expect(notices.status_reason(member)).to eq("Lot ajouté le #{I18n.l(Date.current, format: :day_month)}.")
    end
  end

  context 'once the grouping is submitted' do
    before do
      change_lots([works_lot.id])
      grouping.update!(submitted_at: Time.current, submission_mode: :partial)
    end

    it 'no longer mentions the change' do
      expect(notices.changed_at_for(member.reload)).to be_nil
      expect(notices.alerts_for(member)).to be_empty
    end
  end

  context 'once the grouping is submitted then reopened' do
    before do
      travel_to(18.hours.ago) { change_lots([works_lot.id]) }
      travel_to(12.hours.ago) { grouping.update!(submitted_at: Time.current, submission_mode: :full) }
      grouping.reload.reopen!
    end

    it 'no longer tags the changes made before the last submission' do
      expect(notices.removed_lots_for(member)).to be_empty
      expect(notices.lot_tag_for(member, other_works_lot)).to be_nil
    end

    it 'tags the changes made since the reopening' do
      change_lots([works_lot.id, services_lot.id])

      expect(notices.lot_tag_for(member, services_lot)).to eq(:added)
    end
  end

  context 'when several changes happen on different days' do
    before { member.update!(invitation_token_created_at: 36.hours.ago) }

    it 'dates and names the reason from the change that moved the co-traitant to complete' do
      co_traitant_application.update!(lot_ids: [works_lot.id])
      travel_to(1.day.ago) { change_lots([other_works_lot.id]) }
      change_lots([other_works_lot.id, services_lot.id])

      expect(notices.status_reason(member.reload)).to eq("Lots retirés le #{I18n.l(1.day.ago.to_date, format: :day_month)}.")
      expect(notices.changed_at_for(member).to_date).to eq(Date.current)
    end
  end

  context 'when the co-traitant deselected a typology before the mandataire removed it' do
    let(:services_attribute) do
      create(:market_attribute, public_markets: [public_market], market_types: [MarketType.find_by!(code: 'services')])
    end

    before do
      travel_to(2.days.ago) do
        mandataire_application.update!(lot_ids: [works_lot.id, services_lot.id])
        co_traitant_application.update!(lot_ids: [works_lot.id, services_lot.id])
      end
      MarketAttributeResponse.build_for_attribute(services_attribute, market_application: co_traitant_application).save!
      co_traitant_application.update!(lot_ids: [works_lot.id])
      change_lots([works_lot.id])
    end

    it 'does not blame the mandataire for the truncation' do
      expect(notices.alerts_for(member.reload)).not_to include(:truncated)
    end
  end

  context 'when the mandataire removes a lot then puts it back' do
    before { member.update!(invitation_token_created_at: 36.hours.ago) }

    it 'gives a co-traitant left without lot its lot back, and keeps the reason it has to transmit again' do
      co_traitant_application.update!(lot_ids: [works_lot.id])
      travel_to(1.day.ago) { change_lots([other_works_lot.id]) }
      change_lots([works_lot.id, other_works_lot.id])

      member.reload
      expect(notices.status_reason(member)).to eq("Lots retirés le #{I18n.l(1.day.ago.to_date, format: :day_month)}.")
      expect(notices.changed_at_for(member)).to be_present
      expect(notices.alerts_for(member)).to be_empty
      expect(notices.new_lot_ids_for(member)).to be_empty
    end

    it 'no longer flags the lots of a co-traitant who got them all back' do
      travel_to(1.day.ago) { change_lots([works_lot.id]) }
      change_lots([works_lot.id, other_works_lot.id])

      expect(notices.lots_modified?(member.reload)).to be false
      expect(notices.new_lot_ids_for(member)).to be_empty
      expect(notices.alerts_for(member)).to be_empty
    end
  end

  context 'when the groupement covers a lot without type' do
    let(:untyped_lot) { create(:lot, public_market:, name: 'Lot sans type') }

    before { travel_to(2.days.ago) { mandataire_application.update!(lot_ids: [works_lot.id, other_works_lot.id, untyped_lot.id]) } }

    it 'flags it as bringing a new typology, as the status change does' do
      expect(notices.new_typology_lot_ids_for(member.reload)).to include(untyped_lot.id)
    end
  end
end
