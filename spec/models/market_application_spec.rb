# frozen_string_literal: true

require 'rails_helper'

RSpec.describe MarketApplication, type: :model do
  let(:editor) { create(:editor) }
  let(:public_market) { create(:public_market, :completed, editor:) }

  before do
    allow(SiretValidator).to receive(:valid?).and_return(true)
  end

  describe 'lots association' do
    it 'can be linked to multiple lots' do
      application = create(:market_application, public_market:)
      lot1 = create(:lot, public_market:)
      lot2 = create(:lot, public_market:)
      application.lots << lot1 << lot2

      expect(application.lots).to contain_exactly(lot1, lot2)
    end

    it 'can exist without any lots' do
      application = create(:market_application, public_market:)
      expect(application.lots).to be_empty
    end

    it 'destroys market_application_lots when destroyed' do
      application = create(:market_application, public_market:)
      lot = create(:lot, public_market:)
      application.lots << lot

      expect { application.destroy }.to change(MarketApplicationLot, :count).by(-1)
    end
  end

  describe '#declared_company_name' do
    let(:market_application) { create(:market_application) }
    let(:social_reason) { create(:market_attribute, :text_input, api_name: 'insee', api_key: 'social_reason') }

    it 'reads the company name filled in from the INSEE' do
      create(:market_attribute_response_text_input, market_application:, market_attribute: social_reason,
        value: { 'text' => 'Atlantique Bâtiment SAS' })

      expect(market_application.declared_company_name).to eq('Atlantique Bâtiment SAS')
    end

    it 'is unknown while the INSEE has not filled it in' do
      create(:market_attribute_response_text_input, market_application:, market_attribute: social_reason, value: { 'text' => '' })

      expect(market_application.declared_company_name).to be_nil
    end

    it 'ignores the other text answers of the form' do
      create(:market_attribute_response_text_input, market_application:, value: { 'text' => 'Autre réponse' })

      expect(market_application.declared_company_name).to be_nil
    end
  end

  describe 'siret normalization' do
    it 'stores the siret without surrounding whitespace' do
      application = create(:market_application, public_market:, siret: " 41816609600069 \n")

      expect(application.reload.siret).to eq('41816609600069')
    end

    it 'finds applications by siret given with surrounding whitespace' do
      application = create(:market_application, public_market:, siret: '41816609600069')

      expect(described_class.for_siret('41816609600069 ')).to contain_exactly(application)
    end
  end

  describe 'business validations' do
    it 'requires SIRET to be present' do
      application = build(:market_application, public_market:, siret: nil)

      expect(application).not_to be_valid
      expect(application.errors[:siret]).to be_present
    end

    it 'requires SIRET to have exactly 14 digits' do
      allow(SiretValidator).to receive(:valid?).and_call_original
      application = build(:market_application, public_market:, siret: '123456')

      expect(application).not_to be_valid
      expect(application.errors[:siret]).to be_present
    end

    it 'rejects SIRET with invalid Luhn checksum' do
      allow(SiretValidator).to receive(:valid?).with('12345678901234').and_return(false)

      application = build(:market_application, public_market:, siret: '12345678901234')

      expect(application).not_to be_valid
      expect(application.errors[:siret]).to be_present
    end

    it 'requires public market to be completed' do
      incomplete_market = create(:public_market, editor:, sync_status: :sync_pending)
      application = build(:market_application, public_market: incomplete_market, siret: '12345678901234')

      expect(application).not_to be_valid
      expect(application.errors[:public_market]).to include('must be completed')
    end
  end

  describe 'provider_user_id validation' do
    it 'accepts nil provider_user_id' do
      application = build(:market_application, public_market:, provider_user_id: nil)
      expect(application).to be_valid
    end

    it 'accepts valid provider_user_id' do
      application = build(:market_application, public_market:, provider_user_id: 'editor-user-456')
      expect(application).to be_valid
    end

    it 'rejects provider_user_id longer than 255 characters' do
      application = build(:market_application, public_market:, provider_user_id: 'a' * 256)
      expect(application).not_to be_valid
      expect(application.errors[:provider_user_id]).to be_present
    end
  end

  describe 'attests_no_exclusion_motifs' do
    it 'accepts true' do
      application = build(:market_application, public_market:, attests_no_exclusion_motifs: true)
      expect(application).to be_valid
    end

    it 'accepts false' do
      application = build(:market_application, public_market:, attests_no_exclusion_motifs: false)
      expect(application).to be_valid
    end

    it 'handles Rails boolean type casting' do
      application = build(:market_application, public_market:, attests_no_exclusion_motifs: 1)
      expect(application.attests_no_exclusion_motifs).to be true

      application = build(:market_application, public_market:, attests_no_exclusion_motifs: 0)
      expect(application.attests_no_exclusion_motifs).to be false
    end
  end

  describe '.outside_grouping' do
    let(:public_market) { create(:public_market, :completed) }
    let!(:solo_application) { create(:market_application, public_market:, application_mode: :solo) }
    let!(:application_without_mode) { create(:market_application, public_market:, application_mode: nil) }
    let!(:mandataire_application) { create(:market_application, public_market:, application_mode: :groupement) }
    let!(:co_traitant_application) do
      create(:market_application, public_market:, siret: '41816609600069', application_mode: :groupement)
    end

    before do
      allow(SiretValidator).to receive(:valid?).and_return(true)
      grouping = create(:grouping, public_market:, mandataire_market_application: mandataire_application)
      create(:grouping_member, :co_traitant, grouping:, market_application: co_traitant_application,
        siret: co_traitant_application.siret)
    end

    it 'keeps only the applications that do not belong to a grouping' do
      expect(described_class.outside_grouping).to contain_exactly(solo_application, application_without_mode)
    end
  end

  describe '#complete!' do
    let(:editor) { create(:editor) }
    let(:application) { create(:market_application, public_market:, siret: '12345678901234', identifier: nil) }

    it 'sets completed_at to current time' do
      freeze_time do
        application.complete!
        expect(application.completed_at).to eq(Time.zone.now)
      end
    end
  end

  describe 'application_mode' do
    it 'defaults to nil (no mode chosen yet)' do
      application = build(:market_application, public_market:)
      expect(application.application_mode).to be_nil
    end

    it 'accepts solo, groupement and mixte' do
      application = build(:market_application, public_market:, application_mode: :solo)
      expect(application).to be_solo

      application.application_mode = :groupement
      expect(application).to be_groupement

      application.application_mode = :mixte
      expect(application).to be_mixte
    end

    it 'can be set once from nil on an existing record' do
      application = create(:market_application, public_market:, application_mode: nil)

      expect(application.update(application_mode: :solo)).to be true
    end

    it 'cannot be changed once set on an existing record' do
      application = create(:market_application, public_market:, application_mode: :solo)

      expect(application.update(application_mode: :groupement)).to be false
      expect(application.errors[:application_mode]).to be_present
      expect(application.reload).to be_solo
    end
  end

  describe '#application_mode_choice_required?' do
    it 'returns false when the groupement feature flag is disabled, regardless of mode' do
      allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(false)
      application = build(:market_application, public_market:, application_mode: nil)

      expect(application.application_mode_choice_required?).to be false
    end

    it 'returns true when the flag is enabled and no mode has been chosen yet' do
      allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(true)
      application = build(:market_application, public_market:, application_mode: nil)

      expect(application.application_mode_choice_required?).to be true
    end

    it 'returns false when the flag is enabled but a mode is already set' do
      allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(true)
      application = build(:market_application, public_market:, application_mode: :solo)

      expect(application.application_mode_choice_required?).to be false
    end
  end

  describe '#grouping_legal_type_choice_required?' do
    it 'returns false when the groupement feature flag is disabled, even if a grouping without legal_type exists' do
      allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(false)
      application = create(:market_application, public_market:, application_mode: :groupement)
      create(:grouping, public_market:, mandataire_market_application: application, legal_type: nil)

      expect(application.grouping_legal_type_choice_required?).to be false
    end

    it 'returns true when the flag is enabled, the mode is groupement and legal_type is missing' do
      allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(true)
      application = create(:market_application, public_market:, application_mode: :groupement)
      create(:grouping, public_market:, mandataire_market_application: application, legal_type: nil)

      expect(application.grouping_legal_type_choice_required?).to be true
    end

    it 'returns false when legal_type is already chosen' do
      allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(true)
      application = create(:market_application, public_market:, application_mode: :groupement)
      create(:grouping, public_market:, mandataire_market_application: application, legal_type: :conjoint)

      expect(application.grouping_legal_type_choice_required?).to be false
    end

    it 'returns false when the mode is not groupement' do
      allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(true)
      application = build(:market_application, public_market:, application_mode: :solo)

      expect(application.grouping_legal_type_choice_required?).to be false
    end

    it 'returns false when the application is already completed, even without a legal_type' do
      allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(true)
      application = create(:market_application, :completed, public_market:, application_mode: :groupement)
      create(:grouping, public_market:, mandataire_market_application: application, legal_type: nil)

      expect(application.grouping_legal_type_choice_required?).to be false
    end
  end

  describe '#already_mandataire_elsewhere?' do
    let(:siret) { '73282932000074' }

    it 'returns true when another application for the same SIRET and market is mandataire of a grouping' do
      mandataire_application = create(:market_application, public_market:, siret:, application_mode: :groupement)
      create(:grouping, public_market:, mandataire_market_application: mandataire_application)
      application = create(:market_application, public_market:, siret:, application_mode: :solo)

      expect(application.already_mandataire_elsewhere?).to be true
    end

    it 'returns false when no other application is mandataire' do
      application = create(:market_application, public_market:, siret:, application_mode: :solo)

      expect(application.already_mandataire_elsewhere?).to be false
    end

    it 'returns false for a SIRET that is only co_traitant of a grouping on this market' do
      mandataire_application = create(:market_application, public_market:, siret: '35600000000048', application_mode: :groupement)
      grouping = create(:grouping, public_market:, mandataire_market_application: mandataire_application)
      create(:grouping_member, :co_traitant, grouping:, siret:)

      application = create(:market_application, public_market:, siret:, application_mode: :solo)

      expect(application.already_mandataire_elsewhere?).to be false
    end
  end

  describe '#grouping_composition_choice_required?' do
    it 'returns false when the groupement feature flag is disabled' do
      allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(false)
      application = create(:market_application, public_market:, application_mode: :groupement)
      create(:grouping, public_market:, mandataire_market_application: application, legal_type: :conjoint)

      expect(application.grouping_composition_choice_required?).to be false
    end

    it 'returns false when the legal_type has not been chosen yet' do
      allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(true)
      application = create(:market_application, public_market:, application_mode: :groupement)
      create(:grouping, public_market:, mandataire_market_application: application, legal_type: nil)

      expect(application.grouping_composition_choice_required?).to be false
    end

    it 'returns true when legal_type is chosen but no invitation has been sent yet' do
      allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(true)
      application = create(:market_application, public_market:, application_mode: :groupement)
      grouping = create(:grouping, public_market:, mandataire_market_application: application, legal_type: :conjoint)
      create(:grouping_member, :co_traitant, grouping:, invitation_token_created_at: nil)

      expect(application.grouping_composition_choice_required?).to be true
    end

    it 'returns false once at least one invitation has been sent' do
      allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(true)
      application = create(:market_application, public_market:, application_mode: :groupement)
      grouping = create(:grouping, public_market:, mandataire_market_application: application, legal_type: :conjoint)
      create(:grouping_member, :co_traitant, grouping:, invitation_token_created_at: Time.current)

      expect(application.grouping_composition_choice_required?).to be false
    end

    it 'returns false when the mode is not groupement' do
      allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(true)
      application = build(:market_application, public_market:, application_mode: :solo)

      expect(application.grouping_composition_choice_required?).to be false
    end
  end

  describe '#lot_selection_mode_choice_required?' do
    it 'returns false when the groupement feature flag is disabled' do
      allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(false)
      application = create(:market_application, public_market:, application_mode: :groupement)
      create(:lot, public_market:)

      expect(application.lot_selection_mode_choice_required?).to be false
    end

    it 'returns false when the mode is not groupement' do
      allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(true)
      application = build(:market_application, public_market:, application_mode: :solo)

      expect(application.lot_selection_mode_choice_required?).to be false
    end

    it 'returns false when the public market has no lots' do
      allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(true)
      application = create(:market_application, public_market:, application_mode: :groupement)

      expect(application.lot_selection_mode_choice_required?).to be false
    end

    it 'returns false when the application is already completed' do
      allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(true)
      application = create(:market_application, :completed, public_market:, application_mode: :groupement)
      create(:lot, public_market:)

      expect(application.lot_selection_mode_choice_required?).to be false
    end

    context 'in groupement-only mode (no solo counterpart)' do
      it 'returns true when no lot has been assigned yet' do
        allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(true)
        application = create(:market_application, public_market:, application_mode: :groupement)
        create(:lot, public_market:)

        expect(application.lot_selection_mode_choice_required?).to be true
      end

      it 'returns false for a co_traitant member, even without any lot assigned' do
        allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(true)
        application = create(:market_application, public_market:, siret: '13002526500013', application_mode: :groupement)
        create(:lot, public_market:)
        grouping = create(:grouping, public_market:)
        create(:grouping_member, :co_traitant, grouping:, market_application: application, siret: application.siret)

        expect(application.lot_selection_mode_choice_required?).to be false
      end

      it 'returns false once at least one lot has been assigned' do
        allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(true)
        application = create(:market_application, public_market:, application_mode: :groupement)
        lot = create(:lot, public_market:)
        application.lots << lot

        expect(application.lot_selection_mode_choice_required?).to be false
      end
    end

    context 'in mixte mode (solo counterpart exists)' do
      let(:siret) { '73282932000074' }

      it 'returns true when the groupement application has no lot assigned yet' do
        allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(true)
        create(:market_application, public_market:, siret:, application_mode: :solo)
        application = create(:market_application, public_market:, siret:, application_mode: :groupement)
        create(:lot, public_market:)

        expect(application.lot_selection_mode_choice_required?).to be true
      end

      it 'returns true when the solo application has no lot assigned yet, even if the groupement one has' do
        allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(true)
        create(:market_application, public_market:, siret:, application_mode: :solo)
        application = create(:market_application, public_market:, siret:, application_mode: :groupement)
        create(:grouping, public_market:, mandataire_market_application: application, mixte: true)
        lot = create(:lot, public_market:)
        application.lots << lot

        expect(application.lot_selection_mode_choice_required?).to be true
      end

      it 'returns false once both the solo and groupement applications have at least one lot assigned' do
        allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(true)
        solo = create(:market_application, public_market:, siret:, application_mode: :solo)
        application = create(:market_application, public_market:, siret:, application_mode: :groupement)
        lot1 = create(:lot, public_market:)
        lot2 = create(:lot, public_market:)
        solo.lots << lot1
        application.lots << lot2

        expect(application.lot_selection_mode_choice_required?).to be false
      end
    end
  end

  describe '#groupement_scope_lots' do
    it 'returns an empty relation when the application has no grouping_member' do
      application = create(:market_application, public_market:, application_mode: :solo)

      expect(application.groupement_scope_lots).to be_empty
    end

    it "returns the mandataire's lots for a co_traitant member" do
      mandataire_application = create(:market_application, public_market:, application_mode: :groupement)
      grouping = create(:grouping, public_market:, mandataire_market_application: mandataire_application)
      lot1 = create(:lot, public_market:)
      lot2 = create(:lot, public_market:)
      mandataire_application.lots << lot1 << lot2

      co_traitant_application = create(:market_application, public_market:, application_mode: :groupement)
      create(:grouping_member, :co_traitant, grouping:, market_application: co_traitant_application)

      expect(co_traitant_application.groupement_scope_lots).to contain_exactly(lot1, lot2)
    end

    it 'does not include lots assigned to other co_traitants' do
      mandataire_application = create(:market_application, public_market:, application_mode: :groupement)
      grouping = create(:grouping, public_market:, mandataire_market_application: mandataire_application)
      lot = create(:lot, public_market:)
      mandataire_application.lots << lot

      co_traitant_application = create(:market_application, public_market:, application_mode: :groupement)
      create(:grouping_member, :co_traitant, grouping:, market_application: co_traitant_application)

      other_co_traitant_application = create(:market_application, public_market:, application_mode: :groupement)
      create(:grouping_member, :co_traitant, grouping:, market_application: other_co_traitant_application)
      other_co_traitant_application.lots << create(:lot, public_market:)

      expect(co_traitant_application.groupement_scope_lots).to contain_exactly(lot)
    end
  end

  describe '#declared_lots' do
    let(:mandataire_application) { create(:market_application, public_market:, application_mode: :groupement) }
    let(:scope_lots) { create_list(:lot, 2, public_market:) }
    let(:co_traitant_application) { create(:market_application, public_market:, application_mode: :groupement) }

    before { mandataire_application.lots << scope_lots }

    it "returns the mandataire's lots for a co_traitant of a solidaire grouping" do
      grouping = create(:grouping, public_market:, mandataire_market_application: mandataire_application, legal_type: :solidaire)
      create(:grouping_member, :co_traitant, grouping:, market_application: co_traitant_application)

      expect(co_traitant_application.declared_lots).to match_array(scope_lots)
    end

    it 'returns the lots chosen by a co_traitant of a conjoint grouping' do
      grouping = create(:grouping, public_market:, mandataire_market_application: mandataire_application, legal_type: :conjoint)
      create(:grouping_member, :co_traitant, grouping:, market_application: co_traitant_application)
      co_traitant_application.lots << scope_lots.first

      expect(co_traitant_application.declared_lots).to contain_exactly(scope_lots.first)
    end

    it 'keeps the lots chosen by a co_traitant when the grouping turns solidaire then back to conjoint' do
      grouping = create(:grouping, public_market:, mandataire_market_application: mandataire_application, legal_type: :conjoint)
      create(:grouping_member, :co_traitant, grouping:, market_application: co_traitant_application)
      co_traitant_application.lots << scope_lots.first

      grouping.update!(legal_type: :solidaire)
      grouping.update!(legal_type: :conjoint)

      expect(co_traitant_application.reload.declared_lots).to contain_exactly(scope_lots.first)
    end

    it "returns the application's own lots outside a grouping" do
      expect(mandataire_application.declared_lots).to match_array(scope_lots)
    end
  end

  describe '#solidaire_co_traitant?' do
    it 'returns true for a co_traitant of a solidaire grouping' do
      mandataire_application = create(:market_application, public_market:, application_mode: :groupement)
      grouping = create(:grouping, public_market:, mandataire_market_application: mandataire_application, legal_type: :solidaire)
      co_traitant_application = create(:market_application, public_market:, application_mode: :groupement)
      create(:grouping_member, :co_traitant, grouping:, market_application: co_traitant_application)

      expect(co_traitant_application.solidaire_co_traitant?).to be true
    end

    it 'returns false for a co_traitant of a conjoint grouping' do
      mandataire_application = create(:market_application, public_market:, application_mode: :groupement)
      grouping = create(:grouping, public_market:, mandataire_market_application: mandataire_application, legal_type: :conjoint)
      co_traitant_application = create(:market_application, public_market:, application_mode: :groupement)
      create(:grouping_member, :co_traitant, grouping:, market_application: co_traitant_application)

      expect(co_traitant_application.solidaire_co_traitant?).to be false
    end

    it 'returns false for the mandataire member, even in a solidaire grouping' do
      mandataire_application = create(:market_application, public_market:, application_mode: :groupement)
      create(:grouping, public_market:, mandataire_market_application: mandataire_application, legal_type: :solidaire)

      expect(mandataire_application.solidaire_co_traitant?).to be false
    end

    it 'returns false when the application has no grouping_member' do
      application = create(:market_application, public_market:, application_mode: :solo)

      expect(application.solidaire_co_traitant?).to be false
    end
  end

  describe '#groupement_counterpart' do
    let(:siret) { '73282932000074' }

    it 'finds the groupement application for the same SIRET and market when called on the solo one' do
      solo = create(:market_application, public_market:, siret:, application_mode: :solo)
      groupement = create(:market_application, public_market:, siret:, application_mode: :groupement)

      expect(solo.groupement_counterpart).to eq(groupement)
    end

    it 'returns nil when the application is not mixte-related (only a solo exists)' do
      solo = create(:market_application, public_market:, siret:, application_mode: :solo)

      expect(solo.groupement_counterpart).to be_nil
    end

    it 'ignores the application of the company as co-traitant of another grouping' do
      solo = create(:market_application, public_market:, siret:, application_mode: :solo)
      co_traitant_application = create(:market_application, public_market:, siret:, application_mode: :groupement)
      other_mandataire = create(:market_application, public_market:, siret: '80245139601003', application_mode: :groupement)
      other_grouping = create(:grouping, public_market:, mandataire_market_application: other_mandataire)
      create(:grouping_member, :co_traitant, grouping: other_grouping, market_application: co_traitant_application, siret:)

      expect(solo.groupement_counterpart).to be_nil
    end

    it 'returns nil when the application itself is the groupement one' do
      groupement = create(:market_application, public_market:, siret:, application_mode: :groupement)

      expect(groupement.groupement_counterpart).to be_nil
    end

    it 'returns nil for a solo application that is not part of a mixte pair on another market' do
      other_market = create(:public_market, :completed, editor:)
      create(:market_application, public_market: other_market, siret:, application_mode: :groupement)
      solo = create(:market_application, public_market:, siret:, application_mode: :solo)

      expect(solo.groupement_counterpart).to be_nil
    end
  end

  describe 'mixte pairing' do
    let(:siret) { '73282932000074' }
    let!(:solo) { create(:market_application, public_market:, siret:, application_mode: :solo) }
    let(:groupement) { create(:market_application, public_market:, siret:, application_mode: :groupement) }

    before { allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(true) }

    context 'when the grouping was chosen together with the solo application' do
      before { create(:grouping, public_market:, mandataire_market_application: groupement, mixte: true) }

      it 'pairs the solo application with the groupement one' do
        expect(solo.mixte_groupement_counterpart).to eq(groupement)
        expect(groupement.mixte_solo_counterpart).to eq(solo)
      end
    end

    context 'when the company is also co-traitant of another grouping on the market' do
      before do
        co_traitant_application = create(:market_application, public_market:, siret:, application_mode: :groupement)
        other_mandataire = create(:market_application, public_market:, siret: '80245139601003', application_mode: :groupement)
        other_grouping = create(:grouping, public_market:, mandataire_market_application: other_mandataire)
        create(:grouping_member, :co_traitant, grouping: other_grouping, market_application: co_traitant_application, siret:)
        create(:grouping, public_market:, mandataire_market_application: groupement, mixte: true)
      end

      it 'pairs the solo application with its mixte mandataire application' do
        expect(solo.mixte_groupement_counterpart).to eq(groupement)
      end
    end

    context 'when the grouping was added independently of the solo application' do
      let!(:grouping) { create(:grouping, public_market:, mandataire_market_application: groupement, legal_type: nil) }

      before { create(:lot, public_market:) }

      it 'does not pair the two applications' do
        expect(solo.mixte_groupement_counterpart).to be_nil
        expect(groupement.mixte_solo_counterpart).to be_nil
      end

      it 'still exposes the solo application of the mandataire' do
        expect(groupement.solo_counterpart).to eq(solo)
      end

      it 'does not send the solo application through the groupement wizard steps' do
        expect(solo.next_required_wizard_step).to be_nil
        expect(solo.step_after_application_mode).to eq([solo, :lot_selection])
      end

      it 'keeps the lots of the solo application editable' do
        expect(solo.lot_selection_editable?).to be true
      end

      it 'does not ask lots again once the groupement application has its own, even if the solo one has none' do
        groupement.lots << public_market.lots.first

        expect(groupement.lot_selection_mode_choice_required?).to be false
      end

      it 'does not resolve the solo application to the grouping follow-up' do
        create(:grouping_member, :co_traitant, grouping:, invitation_token_created_at: Time.current)
        grouping.update!(legal_type: :conjoint)

        expect(solo.confirmed_mandataire_grouping_application).to be_nil
      end
    end
  end

  describe '#next_required_wizard_step' do
    it 'does not query for a mixte groupement counterpart when the feature flag is disabled' do
      allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(false)
      application = create(:market_application, public_market:, application_mode: :solo)

      expect(application).not_to receive(:mixte_groupement_counterpart)
      expect(application.next_required_wizard_step).to be_nil
    end

    it 'returns application_mode when the mode has not been chosen yet' do
      allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(true)
      application = build(:market_application, public_market:, application_mode: nil)

      expect(application.next_required_wizard_step).to eq([application, :application_mode])
    end

    it 'returns lot_selection_mode on the groupement counterpart for a mixte solo application when the market has lots' do
      allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(true)
      siret = '73282932000074'
      solo = create(:market_application, public_market:, siret:, application_mode: :solo)
      groupement = create(:market_application, public_market:, siret:, application_mode: :groupement)
      create(:grouping, public_market:, mandataire_market_application: groupement, mixte: true)
      create(:lot, public_market:)

      expect(solo.next_required_wizard_step).to eq([groupement, :lot_selection_mode])
    end

    it 'returns grouping_legal_type on the groupement counterpart when the market has no lots' do
      allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(true)
      siret = '73282932000074'
      solo = create(:market_application, public_market:, siret:, application_mode: :solo)
      groupement = create(:market_application, public_market:, siret:, application_mode: :groupement)
      create(:grouping, public_market:, mandataire_market_application: groupement, legal_type: nil, mixte: true)

      expect(solo.next_required_wizard_step).to eq([groupement, :grouping_legal_type])
    end

    it 'returns grouping_legal_type once lots have been assigned' do
      allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(true)
      application = create(:market_application, public_market:, application_mode: :groupement)
      lot = create(:lot, public_market:)
      application.lots << lot
      create(:grouping, public_market:, mandataire_market_application: application, legal_type: nil)

      expect(application.next_required_wizard_step).to eq([application, :grouping_legal_type])
    end

    it 'returns grouping_composition when the legal_type is chosen but no invitation has been sent' do
      allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(true)
      application = create(:market_application, public_market:, application_mode: :groupement)
      grouping = create(:grouping, public_market:, mandataire_market_application: application, legal_type: :conjoint)
      create(:grouping_member, :co_traitant, grouping:, invitation_token_created_at: nil)

      expect(application.next_required_wizard_step).to eq([application, :grouping_composition])
    end

    it 'returns nil once nothing is required' do
      allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(true)
      application = create(:market_application, public_market:, application_mode: :solo)

      expect(application.next_required_wizard_step).to be_nil
    end
  end

  describe '#confirmed_mandataire_grouping_application' do
    it 'returns nil when the application is not part of a grouping' do
      application = create(:market_application, public_market:, application_mode: :solo)

      expect(application.confirmed_mandataire_grouping_application).to be_nil
    end

    it 'returns nil when the grouping composition has not been confirmed yet' do
      application = create(:market_application, public_market:, application_mode: :groupement)
      create(:grouping, public_market:, mandataire_market_application: application)

      expect(application.confirmed_mandataire_grouping_application).to be_nil
    end

    it 'returns the mandataire application once the grouping composition is confirmed' do
      application = create(:market_application, public_market:, application_mode: :groupement)
      grouping = create(:grouping, public_market:, mandataire_market_application: application)
      create(:grouping_member, :co_traitant, grouping:, invitation_token_created_at: Time.current)

      expect(application.confirmed_mandataire_grouping_application).to eq(application)
    end

    it 'resolves through the groupement counterpart for a mixed solo application' do
      siret = '73282932000074'
      solo = create(:market_application, public_market:, siret:, application_mode: :solo)
      groupement = create(:market_application, public_market:, siret:, application_mode: :groupement)
      grouping = create(:grouping, public_market:, mandataire_market_application: groupement, mixte: true)
      create(:grouping_member, :co_traitant, grouping:, invitation_token_created_at: Time.current)

      expect(solo.confirmed_mandataire_grouping_application).to eq(groupement)
    end
  end

  describe '#step_after_application_mode' do
    it 'skips the welcome page and returns api_data_recovery_status when the mode is solo on a market without lots' do
      application = create(:market_application, public_market:, application_mode: :solo)

      expect(application.step_after_application_mode).to eq([application, :api_data_recovery_status])
    end

    it 'skips the welcome page and returns lot_selection when the mode is solo on a market with lots' do
      application = create(:market_application, public_market:, application_mode: :solo)
      create(:lot, public_market:)

      expect(application.step_after_application_mode).to eq([application, :lot_selection])
    end

    it 'returns lot_selection_mode on the groupement counterpart when the market has lots' do
      siret = '73282932000074'
      solo = create(:market_application, public_market:, siret:, application_mode: :solo)
      groupement = create(:market_application, public_market:, siret:, application_mode: :groupement)
      create(:grouping, public_market:, mandataire_market_application: groupement, mixte: true)
      create(:lot, public_market:)

      expect(solo.step_after_application_mode).to eq([groupement, :lot_selection_mode])
    end

    it 'returns grouping_legal_type on the groupement counterpart when the market has no lots' do
      siret = '73282932000074'
      solo = create(:market_application, public_market:, siret:, application_mode: :solo)
      groupement = create(:market_application, public_market:, siret:, application_mode: :groupement)
      create(:grouping, public_market:, mandataire_market_application: groupement, mixte: true)

      expect(solo.step_after_application_mode).to eq([groupement, :grouping_legal_type])
    end

    it 'still returns lot_selection_mode even when the lots have already been assigned' do
      application = create(:market_application, public_market:, application_mode: :groupement)
      lot = create(:lot, public_market:)
      application.lots << lot
      create(:grouping, public_market:, mandataire_market_application: application, legal_type: :conjoint)

      expect(application.step_after_application_mode).to eq([application, :lot_selection_mode])
    end
  end

  describe '#company_identification_required?' do
    before { allow(SiretValidator).to receive(:valid?).and_return(true) }

    it 'is true for an application when the groupement feature flag is disabled' do
      allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(false)
      application = create(:market_application, public_market:)

      expect(application.company_identification_required?).to be(true)
    end

    it 'is false for a solo application when the groupement feature flag is enabled' do
      allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(true)
      application = create(:market_application, public_market:, application_mode: :solo)

      expect(application.company_identification_required?).to be(false)
    end

    it 'is false for the solo counterpart of a mixed application when the groupement feature flag is enabled' do
      allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(true)
      siret = '73282932000074'
      solo = create(:market_application, public_market:, siret:, application_mode: :solo)
      groupement = create(:market_application, public_market:, siret:, application_mode: :groupement)
      create(:grouping, public_market:, mandataire_market_application: groupement)

      expect(solo.company_identification_required?).to be(false)
    end

    it 'is false for the mandataire of a grouping' do
      application = create(:market_application, public_market:, application_mode: :groupement)
      create(:grouping, public_market:, mandataire_market_application: application)

      expect(application.company_identification_required?).to be(false)
    end

    it 'is false for a co_traitant whose identity was confirmed by the invitation' do
      mandataire_application = create(:market_application, public_market:, application_mode: :groupement)
      grouping = create(:grouping, public_market:, mandataire_market_application: mandataire_application)
      application = create(:market_application, public_market:, siret: '80245139601003', application_mode: :groupement)
      create(:grouping_member, :co_traitant, grouping:, market_application: application, siret: application.siret)

      expect(application.company_identification_required?).to be(false)
    end
  end

  describe '#step_after_company_identification' do
    before { allow(SiretValidator).to receive(:valid?).and_return(true) }

    it 'returns api_data_recovery_status when the market has no lots' do
      application = create(:market_application, public_market:)

      expect(application.step_after_company_identification).to eq(:api_data_recovery_status)
    end

    it 'returns lot_selection when the market has lots' do
      application = create(:market_application, public_market:)
      create(:lot, public_market:)

      expect(application.step_after_company_identification).to eq(:lot_selection)
    end

    it 'returns api_data_recovery_status for a solidaire co_traitant even when the market has lots' do
      mandataire_application = create(:market_application, public_market:, application_mode: :groupement)
      grouping = create(:grouping, public_market:, mandataire_market_application: mandataire_application,
        legal_type: :solidaire)
      application = create(:market_application, public_market:, siret: '80245139601003', application_mode: :groupement)
      create(:grouping_member, :co_traitant, grouping:, market_application: application, siret: application.siret)
      create(:lot, public_market:)

      expect(application.step_after_company_identification).to eq(:api_data_recovery_status)
    end

    it 'returns api_data_recovery_status when the lots were transmitted by the platform' do
      lot = create(:lot, public_market:)
      application = create(:market_application, public_market:, lots_locked: true, lots: [lot])

      expect(application.step_after_company_identification).to eq(:api_data_recovery_status)
    end
  end

  describe '#lot_selection_editable?' do
    before { allow(SiretValidator).to receive(:valid?).and_return(true) }

    it 'returns true when the lots were chosen in Passe Marché' do
      application = create(:market_application, public_market:)

      expect(application.lot_selection_editable?).to be true
    end

    it 'returns false when the lots were transmitted by the platform' do
      application = create(:market_application, public_market:, lots_locked: true)

      expect(application.lot_selection_editable?).to be false
    end

    it 'returns false for a solidaire co_traitant' do
      mandataire_application = create(:market_application, public_market:, application_mode: :groupement)
      grouping = create(:grouping, public_market:, mandataire_market_application: mandataire_application,
        legal_type: :solidaire)
      application = create(:market_application, public_market:, siret: '80245139601003', application_mode: :groupement)
      create(:grouping_member, :co_traitant, grouping:, market_application: application, siret: application.siret)

      expect(application.lot_selection_editable?).to be false
    end

    it 'returns false for the mandataire, whose lots are distributed on the lot selection mode screen' do
      mandataire_application = create(:market_application, public_market:, application_mode: :groupement)
      create(:grouping, public_market:, mandataire_market_application: mandataire_application)

      expect(mandataire_application.reload.lot_selection_editable?).to be false
    end

    it 'returns false for the solo application of a mandataire answering in mixte mode' do
      mandataire_application = create(:market_application, public_market:, siret: '80245139601003', application_mode: :groupement)
      create(:grouping, public_market:, mandataire_market_application: mandataire_application, mixte: true)
      solo_application = create(:market_application, public_market:, siret: '80245139601003', application_mode: :solo)

      expect(solo_application.lot_selection_editable?).to be false
      expect(solo_application.lot_selection_mode_application).to eq(mandataire_application)
    end
  end

  describe '#applicable_market_type_codes' do
    let(:public_market) { create(:public_market, :completed, :multi_type) }
    let(:works_lot) { public_market.lots.find_by!(name: 'Gros œuvre') }
    let(:services_lot) { public_market.lots.find_by!(name: 'Prestations SI') }
    let(:market_application) { create(:market_application, public_market:) }

    it 'returns the types of the declared lots only' do
      market_application.lots = [services_lot]

      expect(market_application.applicable_market_type_codes).to contain_exactly('services')
    end

    it 'returns every declared lot type when lots of several types are declared' do
      market_application.lots = [works_lot, services_lot]

      expect(market_application.applicable_market_type_codes).to contain_exactly('works', 'services')
    end

    it 'keeps the defense code of the market' do
      create(:market_type, :defense)
      public_market.update!(market_type_codes: %w[works services defense])
      market_application.lots = [services_lot]

      expect(market_application.applicable_market_type_codes).to contain_exactly('services', 'defense')
    end

    it 'falls back to every market type when no lot is declared' do
      expect(market_application.applicable_market_type_codes).to match_array(public_market.effective_market_type_codes)
    end

    it 'falls back to every market type when a declared lot has no type' do
      untyped_lot = create(:lot, public_market:)
      market_application.lots = [services_lot, untyped_lot]

      expect(market_application.applicable_market_type_codes).to match_array(public_market.effective_market_type_codes)
    end

    it 'uses the lots of the grouping for a solidaire co-traitant' do
      mandataire_application = create(:market_application, public_market:, application_mode: :groupement)
      mandataire_application.lots = [works_lot]
      grouping = create(:grouping, public_market:, mandataire_market_application: mandataire_application,
        legal_type: :solidaire)
      co_traitant_application = create(:market_application, public_market:, application_mode: :groupement)
      create(:grouping_member, :co_traitant, grouping:, market_application: co_traitant_application)

      expect(co_traitant_application.reload.applicable_market_type_codes).to contain_exactly('works')
    end
  end

  describe '#applicable_market_attributes' do
    let(:public_market) { create(:public_market, :completed, :multi_type) }
    let(:works_type) { MarketType.find_by!(code: 'works') }
    let(:services_type) { MarketType.find_by!(code: 'services') }
    let(:market_application) { create(:market_application, public_market:) }
    let!(:works_attribute) { create(:market_attribute, public_markets: [public_market], market_types: [works_type]) }
    let!(:services_attribute) do
      create(:market_attribute, public_markets: [public_market], market_types: [services_type])
    end
    let!(:untyped_attribute) { create(:market_attribute, public_markets: [public_market]) }

    it 'keeps the attributes of the declared lot types and the untyped ones' do
      market_application.lots = [public_market.lots.find_by!(name: 'Prestations SI')]

      expect(market_application.applicable_market_attributes)
        .to contain_exactly(services_attribute, untyped_attribute)
    end

    it 'only fetches the APIs of the applicable attributes' do
      works_attribute.update!(api_name: 'probtp', api_key: 'probtp_key')
      services_attribute.update!(api_name: 'insee', api_key: 'insee_key')
      market_application.lots = [public_market.lots.find_by!(name: 'Prestations SI')]

      expect(market_application.api_names_to_fetch).to contain_exactly('insee')
    end

    it 'ignores the responses of non applicable attributes when validating the summary' do
      works_email_attribute = create(:market_attribute, :email, public_markets: [public_market],
        market_types: [works_type])
      MarketAttributeResponse::EmailInput.new(market_application:, market_attribute: works_email_attribute,
        text: 'pas-un-email').save!(validate: false)
      market_application.lots = [public_market.lots.find_by!(name: 'Prestations SI')]

      expect(market_application.reload.valid?(:summary)).to be true
    end
  end

  describe '#purge_inapplicable_data!' do
    let(:public_market) { create(:public_market, :completed, :multi_type) }
    let(:works_type) { MarketType.find_by!(code: 'works') }
    let(:services_type) { MarketType.find_by!(code: 'services') }
    let(:market_application) { create(:market_application, public_market:) }
    let!(:works_attribute) do
      create(:market_attribute, :file_upload, public_markets: [public_market], market_types: [works_type],
        api_name: 'qualibat', api_key: 'qualibat_key')
    end
    let!(:services_attribute) do
      create(:market_attribute, :file_upload, public_markets: [public_market], market_types: [services_type])
    end
    let!(:untyped_attribute) do
      create(:market_attribute, :file_upload, public_markets: [public_market], api_name: 'insee', api_key: 'siret')
    end

    before do
      [works_attribute, services_attribute, untyped_attribute].each do |attribute|
        MarketAttributeResponse.build_for_attribute(attribute, market_application:).save!
      end
      market_application.update!(api_fetch_status: {
        'qualibat' => { 'status' => 'completed' },
        'insee' => { 'status' => 'completed' }
      })
      market_application.lots = [public_market.lots.find_by!(name: 'Prestations SI')]
    end

    it 'destroys the responses of the attributes no longer applicable' do
      market_application.purge_inapplicable_data!

      expect(market_application.market_attribute_responses.map(&:market_attribute))
        .to contain_exactly(services_attribute, untyped_attribute)
    end

    it 'forgets the fetch status of the APIs no longer needed so they are fetched again if needed' do
      market_application.purge_inapplicable_data!

      expect(market_application.reload.api_fetch_status.keys).to contain_exactly('insee')
    end

    it 'purges when the declared lots are updated' do
      market_application.update_declared_lots!([public_market.lots.find_by!(name: 'Prestations SI').id])

      expect(market_application.market_attribute_responses.map(&:market_attribute))
        .to contain_exactly(services_attribute, untyped_attribute)
    end

    it 'keeps the responses of a grouping member when the declared lots are updated' do
      allow(SiretValidator).to receive(:valid?).and_return(true)
      market_application.update!(application_mode: :groupement)
      create(:grouping, public_market:, mandataire_market_application: market_application)

      market_application.reload.update_declared_lots!([public_market.lots.find_by!(name: 'Prestations SI').id])

      expect(market_application.market_attribute_responses.map(&:market_attribute))
        .to contain_exactly(works_attribute, services_attribute, untyped_attribute)
    end

    it 'keeps everything when every lot type is declared again' do
      market_application.lots = public_market.lots

      expect { market_application.purge_inapplicable_data! }
        .not_to(change { market_application.market_attribute_responses.count })
    end
  end

  describe '#kept_inapplicable_market_type_codes' do
    let(:public_market) { create(:public_market, :completed, :multi_type) }
    let(:market_application) { create(:market_application, public_market:) }
    let(:services_attribute) do
      create(:market_attribute, public_markets: [public_market], market_types: [MarketType.find_by!(code: 'services')])
    end

    before do
      MarketAttributeResponse.build_for_attribute(services_attribute, market_application:).save!
    end

    it 'names the lot types whose answers are kept but no longer part of the application' do
      market_application.lots = [public_market.lots.find_by!(name: 'Gros œuvre')]

      expect(market_application.kept_inapplicable_market_type_codes).to eq(['services'])
    end

    it 'is empty when every kept answer is still applicable' do
      market_application.lots = [public_market.lots.find_by!(name: 'Prestations SI')]

      expect(market_application.kept_inapplicable_market_type_codes).to be_empty
    end
  end

  describe '#lock_reason' do
    let(:market_application) { create(:market_application, public_market:, application_mode: :groupement) }

    before { allow(SiretValidator).to receive(:valid?).and_return(true) }

    it 'is nil for an application still being filled' do
      expect(market_application.lock_reason).to be_nil
      expect(market_application).not_to be_locked
    end

    it 'is :completed once a solo application is completed' do
      solo_application = create(:market_application, :completed, public_market:)

      expect(solo_application.lock_reason).to eq(:completed)
      expect(solo_application).to be_locked
    end

    it 'is :grouping_submitted once the grouping it belongs to has been submitted' do
      grouping = create(:grouping, public_market:, mandataire_market_application: market_application)
      grouping.update!(submitted_at: Time.current, submission_mode: :partial)

      expect(market_application.reload.lock_reason).to eq(:grouping_submitted)
    end

    it 'stays editable once the mandataire has transmitted its own part' do
      create(:grouping, public_market:, mandataire_market_application: market_application)
      market_application.complete!

      expect(market_application.reload.lock_reason).to be_nil
    end

    it 'is :deadline_passed once the market deadline is over, even while the application is being filled' do
      public_market.update_column(:deadline, 1.day.ago)

      expect(market_application.lock_reason).to eq(:deadline_passed)
    end

    context 'when the application belongs to a co-traitant' do
      let(:mandataire_application) do
        create(:market_application, public_market:, siret: '73282932000074', application_mode: :groupement)
      end
      let(:grouping) { create(:grouping, public_market:, mandataire_market_application: mandataire_application) }

      before { create(:grouping_member, :co_traitant, grouping:, market_application:) }

      it 'stays editable once the co-traitant has transmitted it to the mandataire' do
        market_application.complete!

        expect(market_application.reload.lock_reason).to be_nil
      end

      it 'is :grouping_submitted once the mandataire has submitted the grouping' do
        market_application.complete!
        grouping.update!(submitted_at: Time.current, submission_mode: :full)

        expect(market_application.reload.lock_reason).to eq(:grouping_submitted)
      end

      it 'stays :grouping_submitted once the deadline is over, like the grouping dashboard' do
        grouping.update!(submitted_at: Time.current, submission_mode: :full)
        public_market.update_column(:deadline, 1.day.ago)

        expect(market_application.reload.lock_reason).to eq(:grouping_submitted)
      end
    end
  end

  describe 'submission to the platform' do
    before { allow(SiretValidator).to receive(:valid?).and_return(true) }

    context 'when the application is individual' do
      let(:market_application) { create(:market_application, public_market:, application_mode: :solo) }

      it 'is not submitted while being filled' do
        expect(market_application).not_to be_submitted_to_platform
        expect(market_application.submitted_to_platform_at).to be_nil
      end

      it 'is submitted on its completion' do
        completed_at = Time.zone.local(2026, 10, 20, 10)
        market_application.update!(completed_at:)

        expect(market_application).to be_submitted_to_platform
        expect(market_application.submitted_to_platform_at).to eq(completed_at)
      end
    end

    context 'when the application belongs to a grouping' do
      let(:market_application) { create(:market_application, public_market:, application_mode: :groupement) }
      let!(:grouping) { create(:grouping, public_market:, mandataire_market_application: market_application) }

      it 'is not submitted on its own completion' do
        market_application.complete!

        expect(market_application.reload).not_to be_submitted_to_platform
        expect(market_application.submitted_to_platform_at).to be_nil
      end

      it 'is submitted with its grouping' do
        submitted_at = Time.zone.local(2026, 10, 21, 10)
        grouping.update!(submitted_at:, submission_mode: :full)

        expect(market_application.reload).to be_submitted_to_platform
        expect(market_application.submitted_to_platform_at).to eq(submitted_at)
      end
    end
  end

  describe '#mark_started!' do
    let(:market_application) { create(:market_application, public_market:) }

    it 'marks the application as started' do
      freeze_time do
        expect(market_application.mark_started!).to be(true)
        expect(market_application.reload.started_at).to eq(Time.current)
      end
    end

    it 'keeps the first start date when called again' do
      market_application.mark_started!
      first_started_at = market_application.reload.started_at

      travel(1.hour) { expect(market_application.mark_started!).to be(false) }
      expect(market_application.reload.started_at).to eq(first_started_at)
    end

    it 'does not start the application twice when another request started it first' do
      stale_copy = MarketApplication.find(market_application.id)
      market_application.mark_started!

      expect(stale_copy.mark_started!).to be(false)
    end
  end

  describe '#deletable?' do
    before { allow(SiretValidator).to receive(:valid?).and_return(true) }

    it 'is true for an individual application being filled' do
      expect(create(:market_application, public_market:)).to be_deletable
    end

    it 'is false once the application is completed' do
      expect(create(:market_application, :completed, public_market:)).not_to be_deletable
    end

    it 'is false for a grouping application' do
      expect(create(:market_application, public_market:, application_mode: :groupement)).not_to be_deletable
    end

    it 'is false for a member of a grouping' do
      mandataire_application = create(:market_application, public_market:, application_mode: :groupement)
      grouping = create(:grouping, public_market:, mandataire_market_application: mandataire_application)
      co_traitant_application = create(:market_application, public_market:, siret: '80245139600021')
      create(:grouping_member, :co_traitant, grouping:, siret: co_traitant_application.siret,
        market_application: co_traitant_application)

      expect(co_traitant_application.reload).not_to be_deletable
    end
  end

  describe 'grouping roles' do
    let(:public_market) { create(:public_market, :completed) }
    let(:mandataire_application) do
      create(:market_application, public_market:, siret: '73282932000074', application_mode: :groupement)
    end
    let(:grouping) { create(:grouping, public_market:, mandataire_market_application: mandataire_application) }
    let(:co_traitant_application) do
      create(:market_application, public_market:, siret: '80245139600021', application_mode: :groupement)
    end
    let(:solo_application) { create(:market_application, public_market:, siret: '41816609600069') }

    before do
      allow(SiretValidator).to receive(:valid?).and_return(true)
      create(:grouping_member, :co_traitant, grouping:, siret: co_traitant_application.siret,
        market_application: co_traitant_application)
    end

    it 'identifies members of a grouping' do
      expect(mandataire_application.reload).to be_part_of_grouping
      expect(co_traitant_application.reload).to be_part_of_grouping
      expect(solo_application).not_to be_part_of_grouping
    end

    it 'identifies the co_traitant only' do
      expect(co_traitant_application.reload).to be_co_traitant_of_grouping
      expect(mandataire_application.reload).not_to be_co_traitant_of_grouping
      expect(solo_application).not_to be_co_traitant_of_grouping
    end
  end

  describe '#in_progress?' do
    it 'returns true when not completed' do
      application = build(:market_application, public_market:)
      expect(application.in_progress?).to be true
    end

    it 'returns false when completed' do
      application = build(:market_application, :completed, public_market:)
      expect(application.in_progress?).to be false
    end
  end

  describe 'sync status helpers' do
    let(:application) { create(:market_application, public_market:, siret: '12345678901234', identifier: nil) }

    describe '#sync_in_progress?' do
      it 'returns true for pending status' do
        application.sync_status = 'sync_pending'
        expect(application).to be_sync_in_progress
      end

      it 'returns true for processing status' do
        application.sync_status = 'sync_processing'
        expect(application).to be_sync_in_progress
      end

      it 'returns false for completed status' do
        application.sync_status = 'sync_completed'
        expect(application).not_to be_sync_in_progress
      end

      it 'returns false for failed status' do
        application.sync_status = 'sync_failed'
        expect(application).not_to be_sync_in_progress
      end
    end
  end

  describe 'identifier generation' do
    it 'generates identifier on creation' do
      application = build(:market_application, public_market:, siret: '12345678901234', identifier: nil)

      expect(application.identifier).to be_nil
      application.valid?
      expect(application.identifier).to match(/^VR-\d{4}-[A-Z0-9]{12}$/)
    end

    it 'does not override existing identifier' do
      existing_identifier = 'CUSTOM-ID'
      application = build(:market_application, public_market:, siret: '12345678901234', identifier: existing_identifier)

      application.save!
      expect(application.identifier).to eq(existing_identifier)
    end
  end

  describe 'ActiveStorage attachments' do
    let(:application) { create(:market_application, public_market:, siret: '12345678901234') }

    describe '#attestation' do
      it 'has one attached attestation' do
        expect(application.attestation).to be_an(ActiveStorage::Attached::One)
      end

      it 'can attach an attestation file' do
        application.attestation.attach(
          io: StringIO.new('fake pdf content'),
          filename: 'test_attestation.pdf',
          content_type: 'application/pdf'
        )

        expect(application.attestation).to be_attached
        expect(application.attestation.filename.to_s).to eq('test_attestation.pdf')
        expect(application.attestation.content_type).to eq('application/pdf')
      end
    end

    describe '#documents_package' do
      it 'has one attached documents_package' do
        expect(application.documents_package).to be_an(ActiveStorage::Attached::One)
      end

      it 'can attach a documents package file' do
        application.documents_package.attach(
          io: StringIO.new('fake zip content'),
          filename: 'test_package.zip',
          content_type: 'application/zip'
        )

        expect(application.documents_package).to be_attached
        expect(application.documents_package.filename.to_s).to eq('test_package.zip')
        expect(application.documents_package.content_type).to eq('application/zip')
      end
    end
  end

  describe 'nested attributes for market_attribute_responses' do
    let(:application) { create(:market_application, public_market:, siret: '12345678901234') }
    let(:market_attribute) do
      create(:market_attribute,
        key: 'test_field',
        input_type: 'text_input',
        category_key: 'identite_entreprise',
        subcategory_key: 'identification',
        mandatory: true)
    end

    before do
      public_market.market_attributes << market_attribute
    end

    describe '#market_attribute_responses_attributes=' do
      it 'creates new response when id is empty' do
        expect do
          application.update(
            market_attribute_responses_attributes: {
              '0' => {
                'id' => '',
                'market_attribute_id' => market_attribute.id.to_s,
                'type' => 'TextInput',
                'text' => 'Test value'
              }
            }
          )
        end.to change { application.market_attribute_responses.count }.by(1)

        response = application.market_attribute_responses.last
        expect(response.type).to eq('TextInput')
        expect(response.text).to eq('Test value')
      end

      it 'updates existing response when id is provided' do
        response = application.market_attribute_responses.create!(
          market_attribute:,
          type: 'TextInput',
          text: 'Original value'
        )

        application.update(
          market_attribute_responses_attributes: {
            '0' => {
              'id' => response.id.to_s,
              'market_attribute_id' => market_attribute.id.to_s,
              'type' => 'TextInput',
              'text' => 'Updated value'
            }
          }
        )

        expect(response.reload.text).to eq('Updated value')
      end

      it 'destroys response when _destroy is true' do
        response = application.market_attribute_responses.create!(
          market_attribute:,
          type: 'TextInput',
          text: 'Original value'
        )

        # Rails' accepts_nested_attributes_for with allow_destroy: true will destroy the record
        expect do
          application.update(
            market_attribute_responses_attributes: {
              '0' => {
                'id' => response.id.to_s,
                '_destroy' => '1'
              }
            }
          )
        end.to change { application.market_attribute_responses.count }.by(-1)

        # Response should be destroyed
        expect(MarketAttributeResponse.find_by(id: response.id)).to be_nil
      end
    end

    describe 'nested attributes with person fields' do
      let(:market_attribute) do
        MarketAttribute.find_or_create_by(
          key: 'presentation_intervenants'
        ) do |attr|
          attr.input_type = 'presentation_intervenants'
          attr.category_key = 'capacites_techniques_professionnelles'
          attr.subcategory_key = 'effectifs'
          attr.mandatory = true
        end
      end

      it 'creates response with person data' do
        timestamp = '1738234567890'
        application.update(
          market_attribute_responses_attributes: {
            '0' => {
              'id' => '',
              'market_attribute_id' => market_attribute.id.to_s,
              'type' => 'PresentationIntervenants',
              "person_#{timestamp}_nom" => 'Dupont',
              "person_#{timestamp}_prenoms" => 'Jean',
              "person_#{timestamp}_titres" => 'Ingénieur'
            }
          }
        )

        response = application.market_attribute_responses.last
        expect(response.get_item_field(timestamp, 'nom')).to eq('Dupont')
        expect(response.get_item_field(timestamp, 'prenoms')).to eq('Jean')
        expect(response.get_item_field(timestamp, 'titres')).to eq('Ingénieur')
      end

      it 'handles multiple persons' do
        timestamp1 = '1738234567890'
        timestamp2 = '1738234567891'
        timestamp3 = '1738234567892'

        application.update(
          market_attribute_responses_attributes: {
            '0' => {
              'id' => '',
              'market_attribute_id' => market_attribute.id.to_s,
              'type' => 'PresentationIntervenants',
              "person_#{timestamp1}_nom" => 'Dupont',
              "person_#{timestamp2}_nom" => 'Martin',
              "person_#{timestamp3}_nom" => 'Durand'
            }
          }
        )

        response = application.market_attribute_responses.last
        expect(response.persons.length).to eq(3)
        expect(response.get_item_field(timestamp1, 'nom')).to eq('Dupont')
        expect(response.get_item_field(timestamp2, 'nom')).to eq('Martin')
        expect(response.get_item_field(timestamp3, 'nom')).to eq('Durand')
      end

      it 'does not clear unsubmitted person fields on update' do
        t1 = '1738234567890'
        t2 = '1738234567891'
        t3 = '1738234567892'

        response = application.market_attribute_responses.create!(
          market_attribute:,
          type: 'PresentationIntervenants'
        )

        # Create initial data with 3 persons
        response.assign_attributes("person_#{t1}_nom" => 'Dupont', "person_#{t2}_nom" => 'Martin',
          "person_#{t3}_nom" => 'Durand')
        response.save!

        # Update only t1 and t3 - t2 remains unchanged
        application.update(
          market_attribute_responses_attributes: {
            '0' => {
              'id' => response.id.to_s,
              'market_attribute_id' => market_attribute.id.to_s,
              "person_#{t1}_nom" => 'Dupont Updated',
              "person_#{t3}_nom" => 'Durand Updated'
            }
          }
        )

        response.reload
        expect(response.get_item_field(t1, 'nom')).to eq('Dupont Updated')
        expect(response.get_item_field(t2, 'nom')).to eq('Martin')
        expect(response.get_item_field(t3, 'nom')).to eq('Durand Updated')
      end

      it 'handles person fields with different timestamps' do
        timestamp1 = '1738234567890'
        timestamp2 = '1738234567895' # Gap in timestamps

        application.update(
          market_attribute_responses_attributes: {
            '0' => {
              'id' => '',
              'market_attribute_id' => market_attribute.id.to_s,
              'type' => 'PresentationIntervenants',
              "person_#{timestamp1}_nom" => 'Dupont',
              "person_#{timestamp2}_nom" => 'Martin'
            }
          }
        )

        response = application.market_attribute_responses.last
        # With timestamp-based storage, timestamps can have any value
        expect(response.persons.length).to eq(2)
        expect(response.get_item_field(timestamp1, 'nom')).to eq('Dupont')
        expect(response.get_item_field(timestamp2, 'nom')).to eq('Martin')
      end
    end

    # NOTE: build_market_attribute_response was removed in favor of Rails' standard
    # accepts_nested_attributes_for implementation which automatically builds
    # the correct STI class based on the 'type' parameter
  end

  describe '#accessible_by?' do
    let(:user) { create(:user) }
    let(:other_user) { create(:user) }

    it 'returns true when user_id is nil (first come, first served)' do
      application = build(:market_application, public_market:, user: nil)

      expect(application.accessible_by?(user)).to be true
    end

    it 'returns true when user_id matches the given user' do
      application = build(:market_application, public_market:, user:)

      expect(application.accessible_by?(user)).to be true
    end

    it 'returns false when user_id belongs to another user' do
      application = build(:market_application, public_market:, user: other_user)

      expect(application.accessible_by?(user)).to be false
    end
  end

  describe 'context-aware validation' do
    let(:public_market) do
      create(:public_market, :completed, editor:).tap do |market|
        # Create attributes for two different steps
        create(:market_attribute, :text_input, public_markets: [market],
          subcategory_key: 'step_one',
          mandatory: true)
        create(:market_attribute, :text_input, public_markets: [market],
          subcategory_key: 'step_two',
          mandatory: true)
      end
    end

    let(:application) { create(:market_application, public_market:, siret: '12345678901234') }

    let(:step_one_attribute) { public_market.market_attributes.find_by(subcategory_key: 'step_one') }
    let(:step_two_attribute) { public_market.market_attributes.find_by(subcategory_key: 'step_two') }

    before do
      # Create invalid responses for both steps (bypass validation during creation)
      # Use text exceeding max length to trigger validation error
      response_one = application.market_attribute_responses.build(
        market_attribute: step_one_attribute,
        type: 'TextInput',
        value: { 'text' => 'a' * 10_001 }, # Exceeds max length, will fail validation
        source: :manual
      )
      response_one.save(validate: false)

      response_two = application.market_attribute_responses.build(
        market_attribute: step_two_attribute,
        type: 'TextInput',
        value: { 'text' => 'a' * 10_001 }, # Exceeds max length, will fail validation
        source: :manual
      )
      response_two.save(validate: false)

      # Reload to ensure associations are fresh
      application.reload
    end

    it 'sets current_validation_step when validating with context' do
      expect(application.current_validation_step).to be_nil

      application.valid?(:step_one)

      expect(application.current_validation_step).to eq(:step_one)
    end

    it 'only validates responses for the current step' do
      # When validating step_one, only step_one response should cause errors
      expect(application.valid?(:step_one)).to be false
      expect(application.errors[:siret]).to be_empty
      expect(application.errors.messages.keys.map(&:to_s)).to include('market_attribute_responses.text')
    end

    it 'does not validate responses from other steps' do
      # Clear errors and validate step_one with valid data
      step_one_response = application.market_attribute_responses.find_by(market_attribute: step_one_attribute)
      step_one_response.update_column(:value, { 'text' => 'valid text' })

      # Now step_one validation should pass even though step_two response is invalid
      expect(application.valid?(:step_one)).to be true
    end

    it 'skips validation for responses not in the current step' do
      step_two_response = application.market_attribute_responses.find_by(market_attribute: step_two_attribute)

      # When validating step_one, step_two response should not be validated
      application.valid?(:step_one)

      expect(step_two_response.should_validate_for_current_step?).to be false
    end

    it 'validates responses in the current step' do
      step_one_response = application.market_attribute_responses.find_by(market_attribute: step_one_attribute)

      application.valid?(:step_one)

      expect(step_one_response.should_validate_for_current_step?).to be true
    end

    it 'matches responses by subcategory_key not category_key' do # rubocop:disable Metrics/BlockLength
      # Create two attributes with the same category but different subcategories
      same_category_attr1 = create(:market_attribute, :text_input,
        public_markets: [public_market],
        category_key: 'identite', # Same category
        subcategory_key: 'subcategory_a', # Different subcategory
        mandatory: true)

      same_category_attr2 = create(:market_attribute, :text_input,
        public_markets: [public_market],
        category_key: 'identite', # Same category
        subcategory_key: 'subcategory_b', # Different subcategory
        mandatory: true)

      # Create responses for both
      response_a = application.market_attribute_responses.build(
        market_attribute: same_category_attr1,
        type: 'TextInput',
        value: {},
        source: :manual
      )
      response_a.save(validate: false)

      response_b = application.market_attribute_responses.build(
        market_attribute: same_category_attr2,
        type: 'TextInput',
        value: {},
        source: :manual
      )
      response_b.save(validate: false)

      application.reload

      # Validate only subcategory_a
      application.valid?(:subcategory_a)

      # Response A should be validated (belongs to subcategory_a)
      expect(response_a.should_validate_for_current_step?).to be true

      # Response B should NOT be validated (belongs to subcategory_b, even though same category)
      expect(response_b.should_validate_for_current_step?).to be false
    end
  end

  describe 'scopes' do
    let(:user) { create(:user) }
    let(:other_user) { create(:user, email: 'other@example.com') }

    describe '.for_user' do
      it 'returns only applications belonging to the given user' do
        mine = create(:market_application, public_market:, user:)
        create(:market_application, public_market:, user: other_user)

        expect(described_class.for_user(user)).to contain_exactly(mine)
      end
    end

    describe '.for_siret' do
      it 'returns only applications matching the given SIRET' do
        matching = create(:market_application, public_market:, siret: '73282932000074')
        create(:market_application, public_market:, siret: '41816609600069')

        expect(described_class.for_siret('73282932000074')).to contain_exactly(matching)
      end
    end
  end
end
