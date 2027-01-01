# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Candidate::StartAdditionalApplication, type: :interactor do
  let(:editor) { create(:editor) }
  let(:public_market) { create(:public_market, :completed, editor:) }
  let(:siret) { '73282932000074' }
  let(:user) { create(:user) }

  before { allow(SiretValidator).to receive(:valid?).and_return(true) }

  describe '.call' do
    context 'when starting a grouping after a transmitted individual application' do
      subject(:result) { described_class.call(market_application: solo_application, application_mode: 'groupement') }

      let!(:solo_application) do
        create(:market_application, :completed, public_market:, siret:, user:, application_mode: :solo,
          provider_user_id: 'editor-user-42')
      end

      it 'creates a distinct groupement application for the same company and candidate' do
        expect(result).to be_success
        expect(result.created).to be true
        expect(result.market_application).to be_groupement
        expect(result.market_application).not_to eq(solo_application)
        expect(result.market_application).to have_attributes(siret:, user:, public_market:, provider_user_id: 'editor-user-42')
      end

      it 'makes the company mandataire of a grouping that is not mixte' do
        grouping = result.market_application.mandataire_grouping

        expect(grouping).to be_present
        expect(grouping).not_to be_mixte
      end

      it 'leaves the individual application untouched' do
        expect { result }.not_to(change { solo_application.reload.attributes })
      end

      it 'does not pair the two applications' do
        expect(solo_application.mixte_groupement_counterpart).to be_nil
        expect(result.market_application.mixte_solo_counterpart).to be_nil
      end

      it 'creates nothing outside the consultation lock' do
        allow(public_market).to receive(:with_lock)

        expect { result }.not_to change(MarketApplication, :count)
      end
    end

    context 'when starting an individual application after a grouping' do
      subject(:result) { described_class.call(market_application: groupement_application, application_mode: 'solo') }

      let!(:groupement_application) do
        create(:market_application, public_market:, siret:, user:, application_mode: :groupement)
      end

      before { create(:grouping, public_market:, mandataire_market_application: groupement_application) }

      it 'creates a distinct individual application for the same company and candidate' do
        expect(result).to be_success
        expect(result.market_application).to be_solo
        expect(result.market_application).to have_attributes(siret:, user:, public_market:)
      end

      it 'does not touch the grouping' do
        expect { result }.not_to change(Grouping, :count)
        expect(groupement_application.reload.mandataire_grouping.mandataire_market_application).to eq(groupement_application)
      end
    end

    context 'when the company already has an individual application' do
      let!(:solo_application) { create(:market_application, public_market:, siret:, user:, application_mode: :solo) }

      it 'refuses a second one' do
        result = described_class.call(market_application: solo_application, application_mode: 'solo')

        expect(result).to be_failure
        expect(result.errors[:application_mode]).to include(I18n.t('candidate.validations.already_solo'))
      end
    end

    context 'when the company is already mandataire of a grouping on this market' do
      let!(:solo_application) { create(:market_application, public_market:, siret:, user:, application_mode: :solo) }

      before do
        groupement_application = create(:market_application, public_market:, siret:, user:, application_mode: :groupement)
        create(:grouping, public_market:, mandataire_market_application: groupement_application)
      end

      it 'refuses a second grouping without creating anything' do
        result = nil

        expect { result = described_class.call(market_application: solo_application, application_mode: 'groupement') }
          .not_to change(MarketApplication, :count)
        expect(result).to be_failure
        expect(result.errors[:application_mode]).to include(I18n.t('candidate.validations.already_mandataire'))
      end
    end

    context 'when the company is only co-traitant of another grouping' do
      let!(:co_traitant_application) do
        create(:market_application, public_market:, siret:, user:, application_mode: :groupement)
      end

      before do
        other_mandataire = create(:market_application, public_market:, siret: '80245139601003', application_mode: :groupement)
        other_grouping = create(:grouping, public_market:, mandataire_market_application: other_mandataire)
        create(:grouping_member, :co_traitant, grouping: other_grouping, market_application: co_traitant_application, siret:)
      end

      it 'lets it start its own grouping as mandataire' do
        result = described_class.call(market_application: co_traitant_application, application_mode: 'groupement')

        expect(result).to be_success
        expect(result.market_application).not_to eq(co_traitant_application)
        expect(result.market_application).to be_mandataire_of_grouping
      end

      it 'lets it start an individual application' do
        result = described_class.call(market_application: co_traitant_application, application_mode: 'solo')

        expect(result).to be_success
        expect(result.market_application).to be_solo
      end
    end

    context 'when the deadline has passed' do
      let!(:solo_application) { create(:market_application, :completed, public_market:, siret:, user:, application_mode: :solo) }

      before { public_market.update_column(:deadline, 1.day.ago) }

      it 'refuses to start a new application' do
        result = described_class.call(market_application: solo_application, application_mode: 'groupement')

        expect(result).to be_failure
        expect(result.errors[:base]).to include(I18n.t('candidate.validations.deadline_passed_for_new_application'))
      end
    end

    context 'when the deadline passes while waiting for the consultation lock' do
      let!(:solo_application) { create(:market_application, :completed, public_market:, siret:, user:, application_mode: :solo) }

      before do
        allow(public_market).to receive(:with_lock).and_wrap_original do |original, &block|
          public_market.update_column(:deadline, 1.minute.ago)
          original.call(&block)
        end
        allow(solo_application).to receive(:public_market).and_return(public_market)
      end

      it 'refuses to start the application' do
        result = described_class.call(market_application: solo_application, application_mode: 'groupement')

        expect(result).to be_failure
        expect(result.errors[:base]).to include(I18n.t('candidate.validations.deadline_passed_for_new_application'))
      end
    end

    context 'with an unknown application mode' do
      let!(:solo_application) { create(:market_application, public_market:, siret:, user:, application_mode: :solo) }

      it 'refuses mixte, which is only offered on the first choice' do
        result = described_class.call(market_application: solo_application, application_mode: 'mixte')

        expect(result).to be_failure
        expect(result.errors[:application_mode]).to include(I18n.t('candidate.validations.application_mode_invalid'))
      end
    end
  end
end
