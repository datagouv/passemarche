# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Candidate::FindMarketApplication, type: :interactor do
  let(:editor) { create(:editor) }
  let(:public_market) { create(:public_market, :completed, editor:) }
  let(:siret) { '73282932000074' }
  let(:market_application) { create(:market_application, public_market:, siret:) }

  describe '.call' do
    context 'when no market_application_id is provided' do
      it 'fails with a base error' do
        result = described_class.call(siret:, email: 'anyone@example.com', market_application_id: nil)

        expect(result).to be_failure
        expect(result.errors[:base]).to include(I18n.t('candidate.request_magic_link.no_market_context'))
      end
    end

    context 'when the SIRET does not match the identified application' do
      before { market_application }

      it 'fails with a base error' do
        result = described_class.call(siret: 'wrong_siret', email: 'anyone@example.com',
          market_application_id: market_application.identifier)

        expect(result).to be_failure
        expect(result.errors[:base]).to be_present
      end
    end

    context 'when the application is found (first access)' do
      before { market_application }

      it 'succeeds and sets reconnection to false' do
        result = described_class.call(siret:, email: 'anyone@example.com',
          market_application_id: market_application.identifier)

        expect(result).to be_success
        expect(result.reconnection).to be false
        expect(result.market_application).to eq(market_application)
      end
    end

    context 'when multiple applications exist for the same SIRET' do
      let(:other_public_market) { create(:public_market, :completed, editor:) }
      let(:other_application) { create(:market_application, public_market: other_public_market, siret:) }

      before { market_application && other_application }

      it 'finds the application matching the identifier' do
        result = described_class.call(siret:, email: 'anyone@example.com',
          market_application_id: other_application.identifier)

        expect(result).to be_success
        expect(result.market_application).to eq(other_application)
      end
    end

    context 'when a market application exists with a user (reconnection)' do
      let(:user) { create(:user, email: 'original@example.com') }

      before { market_application.update!(user:) }

      it 'succeeds when email matches' do
        result = described_class.call(siret:, email: 'original@example.com',
          market_application_id: market_application.identifier)

        expect(result).to be_success
        expect(result.reconnection).to be true
      end

      it 'succeeds when email matches with different casing' do
        result = described_class.call(siret:, email: 'ORIGINAL@EXAMPLE.COM',
          market_application_id: market_application.identifier)

        expect(result).to be_success
      end

      it 'fails when email does not match' do
        result = described_class.call(siret:, email: 'wrong@example.com',
          market_application_id: market_application.identifier)

        expect(result).to be_failure
        expect(result.errors[:email]).to be_present
      end
    end

    context 'when another application for the same SIRET on the same market already has a user' do
      let(:other_application) { create(:market_application, public_market:, siret:) }
      let(:user) { create(:user, email: 'original@example.com') }

      before do
        market_application
        other_application.update!(user:)
      end

      it 'fails when email does not match the existing user' do
        result = described_class.call(siret:, email: 'different@example.com',
          market_application_id: market_application.identifier)

        expect(result).to be_failure
        expect(result.errors[:email]).to be_present
      end

      it 'succeeds when email matches the existing user' do
        result = described_class.call(siret:, email: 'original@example.com',
          market_application_id: market_application.identifier)

        expect(result).to be_success
        expect(result.reconnection).to be true
      end

      it 'targets the already linked application for reconnection' do
        result = described_class.call(siret:, email: 'original@example.com',
          market_application_id: market_application.identifier)

        expect(result).to be_success
        expect(result.market_application).to eq(other_application)
      end
    end

    context 'when the company has a grouping and the editor then created an individual application' do
      let(:user) { create(:user, email: 'original@example.com') }
      let!(:groupement_application) do
        create(:market_application, public_market:, siret:, user:, application_mode: :groupement)
      end
      let!(:solo_application) { create(:market_application, public_market:, siret:, application_mode: :solo) }

      it 'sends the link to the individual application, not to the grouping' do
        result = described_class.call(siret:, email: 'original@example.com',
          market_application_id: solo_application.identifier)

        expect(result).to be_success
        expect(result.market_application).to eq(solo_application)
      end

      it 'still requires the email of the candidate already known for the company' do
        result = described_class.call(siret:, email: 'different@example.com',
          market_application_id: solo_application.identifier)

        expect(result).to be_failure
        expect(result.errors[:email]).to be_present
      end
    end

    context 'when the company is also co-traitant of another grouping, known under another email' do
      let(:user) { create(:user, email: 'original@example.com') }
      let!(:solo_application) { create(:market_application, public_market:, siret:, user:, application_mode: :solo) }
      let!(:groupement_application) { create(:market_application, public_market:, siret:, application_mode: :groupement) }

      before do
        other_mandataire = create(:market_application, public_market:, siret: '80245139601003', application_mode: :groupement)
        other_grouping = create(:grouping, public_market:, mandataire_market_application: other_mandataire)
        co_traitant_application = create(:market_application, public_market:, siret:, application_mode: :groupement,
          user: create(:user, email: 'cotraitant@example.com'))
        create(:grouping_member, :co_traitant, grouping: other_grouping, market_application: co_traitant_application, siret:,
          email: 'cotraitant@example.com')
      end

      it 'checks the email against the company own application, not the co-traitance' do
        result = described_class.call(siret:, email: 'original@example.com',
          market_application_id: groupement_application.identifier)

        expect(result).to be_success
        expect(result.market_application).to eq(groupement_application)
      end
    end

    context 'when multiple linked applications exist for the same SIRET and market' do
      let(:existing_user) { create(:user, email: 'original@example.com') }
      let(:completed_application) do
        create(:market_application, :completed, public_market:, siret:, user: existing_user, completed_at: 2.days.ago)
      end
      let(:in_progress_application) { create(:market_application, public_market:, siret:, user: existing_user) }

      before do
        completed_application
        in_progress_application
      end

      it 'prefers the completed linked application' do
        result = described_class.call(siret:, email: 'original@example.com',
          market_application_id: market_application.identifier)

        expect(result).to be_success
        expect(result.reconnection).to be true
        expect(result.market_application).to eq(completed_application)
      end
    end

    context 'when the application belongs to a grouping member' do
      let(:mandataire_application) { create(:market_application, public_market:, siret: '39393926500045', application_mode: :groupement) }
      let(:grouping) { create(:grouping, public_market:, mandataire_market_application: mandataire_application) }
      let(:grouping_member) do
        create(:grouping_member, :co_traitant, grouping:, public_market:, siret:, email: 'cotraitant@example.com')
      end

      before do
        allow(SiretValidator).to receive(:valid?).and_return(true)
        grouping_member.update!(market_application:)
      end

      it 'fails when the email does not match the grouping member email' do
        result = described_class.call(siret:, email: 'wrong@example.com',
          market_application_id: market_application.identifier)

        expect(result).to be_failure
        expect(result.errors[:email]).to be_present
      end

      it 'succeeds and targets the invited application when the email matches' do
        result = described_class.call(siret:, email: 'cotraitant@example.com',
          market_application_id: market_application.identifier)

        expect(result).to be_success
        expect(result.reconnection).to be false
        expect(result.market_application).to eq(market_application)
      end

      context 'when another application for the same SIRET and market already has a user' do
        let(:user) { create(:user, email: 'original@example.com') }
        let!(:other_application) { create(:market_application, public_market:, siret:, user:) }

        it 'still targets the invited grouping member application, not the unrelated linked one' do
          result = described_class.call(siret:, email: 'cotraitant@example.com',
            market_application_id: market_application.identifier)

          expect(result).to be_success
          expect(result.reconnection).to be false
          expect(result.market_application).to eq(market_application)
        end
      end

      context 'when the grouping member already has a user linked to their application (reconnection)' do
        let(:user) { create(:user, email: 'cotraitant@example.com') }

        before { market_application.update!(user:) }

        it 'sets reconnection to true so the user receives the reconnection email' do
          result = described_class.call(siret:, email: 'cotraitant@example.com',
            market_application_id: market_application.identifier)

          expect(result).to be_success
          expect(result.reconnection).to be true
          expect(result.market_application).to eq(market_application)
        end
      end
    end

    context 'when another application for the same SIRET on a different market already has a user' do
      let(:other_public_market) { create(:public_market, :completed, editor:) }
      let(:other_application) { create(:market_application, public_market: other_public_market, siret:) }
      let(:user) { create(:user, email: 'original@example.com') }

      before do
        market_application
        other_application.update!(user:)
      end

      it 'succeeds with a different email' do
        result = described_class.call(siret:, email: 'different@example.com',
          market_application_id: market_application.identifier)

        expect(result).to be_success
        expect(result.reconnection).to be false
      end
    end
  end
end
