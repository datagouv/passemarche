# frozen_string_literal: true

require 'rails_helper'

RSpec.describe MarketApplicationAccess do
  let(:public_market) { create(:public_market, :completed) }
  let(:mandataire_user) { create(:user) }
  let(:mandataire_application) do
    create(:market_application, public_market:, application_mode: :groupement, user: mandataire_user)
  end
  let(:grouping) { create(:grouping, public_market:, mandataire_market_application: mandataire_application) }
  let(:co_traitant_member) { create(:grouping_member, :co_traitant, grouping:, email: 'contact@cotraitant.fr') }
  let(:co_traitant_application) do
    create(:market_application, public_market:, application_mode: :groupement, siret: co_traitant_member.siret).tap do |application|
      co_traitant_member.update!(market_application: application)
    end
  end

  before do
    allow(SiretValidator).to receive(:valid?).and_return(true)
  end

  def resolve(user:, market_application:, session_application:)
    described_class.resolve(user:, market_application:, session_application:)
  end

  describe '.resolve' do
    context 'when the user owns the application opened in session' do
      subject(:access) do
        resolve(user: mandataire_user, market_application: mandataire_application, session_application: mandataire_application)
      end

      it 'resolves an own access' do
        expect(access).to be_own
        expect(access).not_to be_delegated
      end
    end

    context 'when the user owns the application but the session holds another siret' do
      it 'refuses access' do
        other_application = create(:market_application, public_market:, siret: '35600000000048')

        expect(resolve(user: mandataire_user, market_application: mandataire_application, session_application: other_application)).to be_nil
      end
    end

    context 'when an unclaimed application is the one opened in session' do
      it 'resolves an own access' do
        co_traitant_user = create(:user)

        access = resolve(user: co_traitant_user, market_application: co_traitant_application, session_application: co_traitant_application)

        expect(access).to be_own
      end
    end

    context 'when an application claimed by someone else is the one opened in session' do
      it 'refuses access' do
        co_traitant_application.update!(user: create(:user))

        expect(resolve(user: create(:user), market_application: co_traitant_application, session_application: co_traitant_application)).to be_nil
      end
    end

    context 'when the mandataire opens the application of a co-traitant of their grouping' do
      subject(:access) do
        resolve(user: mandataire_user, market_application: co_traitant_application, session_application: mandataire_application)
      end

      it 'resolves a delegated access for the mandataire' do
        expect(access).to be_delegated
        expect(access).not_to be_own
      end

      it 'exposes the edited co-traitant and the mandataire application' do
        expect(access.edited_member).to eq(co_traitant_member)
        expect(access.mandataire_application).to eq(mandataire_application)
      end

      it 'uses the co-traitant email as contact email' do
        expect(access.contact_email).to eq('contact@cotraitant.fr')
      end
    end

    context 'when the co-traitant application is already claimed by the co-traitant' do
      it 'still resolves a delegated access for the mandataire' do
        co_traitant_application.update!(user: create(:user))

        access = resolve(user: mandataire_user, market_application: co_traitant_application, session_application: mandataire_application)

        expect(access).to be_delegated
      end
    end

    context 'when the session holds the mandataire application of another user' do
      it 'refuses access' do
        expect(resolve(user: create(:user), market_application: co_traitant_application, session_application: mandataire_application)).to be_nil
      end
    end

    context 'when the session holds the mandataire application of another grouping' do
      it 'refuses access' do
        other_mandataire_application = create(:market_application, public_market:, application_mode: :groupement,
          siret: '35600000000048', user: mandataire_user)
        create(:grouping, public_market:, mandataire_market_application: other_mandataire_application)

        expect(resolve(user: mandataire_user, market_application: co_traitant_application,
          session_application: other_mandataire_application)).to be_nil
      end
    end

    context 'when the mandataire opens the application of another mandataire' do
      it 'refuses access' do
        other_mandataire_application = create(:market_application, public_market:, application_mode: :groupement,
          siret: '35600000000048')
        create(:grouping, public_market:, mandataire_market_application: other_mandataire_application)

        expect(resolve(user: mandataire_user, market_application: other_mandataire_application,
          session_application: mandataire_application)).to be_nil
      end
    end

    context 'when a co-traitant opens the application of another co-traitant of the grouping' do
      it 'refuses access' do
        co_traitant_user = create(:user)
        other_member = create(:grouping_member, :co_traitant, grouping:)
        other_application = create(:market_application, public_market:, application_mode: :groupement,
          siret: other_member.siret, user: co_traitant_user)
        other_member.update!(market_application: other_application)

        expect(resolve(user: co_traitant_user, market_application: co_traitant_application,
          session_application: other_application)).to be_nil
      end
    end

    context 'when the application is a solo application' do
      it 'refuses delegation' do
        solo_application = create(:market_application, public_market:, siret: '35600000000048')

        expect(resolve(user: mandataire_user, market_application: solo_application, session_application: mandataire_application)).to be_nil
      end
    end

    it 'returns nil without user' do
      expect(resolve(user: nil, market_application: mandataire_application, session_application: mandataire_application)).to be_nil
    end

    it 'returns nil without session application' do
      expect(resolve(user: mandataire_user, market_application: mandataire_application, session_application: nil)).to be_nil
    end
  end

  describe '#contact_email' do
    it 'uses the user email for an own access' do
      access = resolve(user: mandataire_user, market_application: mandataire_application, session_application: mandataire_application)

      expect(access.contact_email).to eq(mandataire_user.email)
    end
  end
end
