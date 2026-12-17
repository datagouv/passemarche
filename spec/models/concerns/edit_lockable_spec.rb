# frozen_string_literal: true

require 'rails_helper'

RSpec.describe EditLockable do
  let(:market_application) { create(:market_application) }
  let(:mandataire) { create(:user) }
  let(:co_traitant) { create(:user) }

  describe '#lock_edit!' do
    it 'locks a free application for the user until the end of the edit session' do
      freeze_time do
        expect(market_application.lock_edit!(mandataire)).to be true

        market_application.reload
        expect(market_application.edit_lock_holder).to eq(mandataire)
        expect(market_application.edit_locked_until).to eq(MarketApplication::EDIT_SESSION_TIMEOUT.from_now)
      end
    end

    it 'extends the lock of the user who already holds it' do
      market_application.lock_edit!(mandataire)

      travel 10.minutes do
        expect(market_application.lock_edit!(mandataire)).to be true
        expect(market_application.reload.edit_locked_until).to be_within(1.second).of(MarketApplication::EDIT_SESSION_TIMEOUT.from_now)
      end
    end

    it 'refuses the lock while someone else holds it' do
      market_application.lock_edit!(co_traitant)

      expect(market_application.lock_edit!(mandataire)).to be false
      expect(market_application.reload.edit_lock_holder).to eq(co_traitant)
    end

    it 'hands the lock over once the holder stayed inactive for the whole edit session' do
      market_application.lock_edit!(co_traitant)

      travel(MarketApplication::EDIT_SESSION_TIMEOUT + 1.second) do
        expect(market_application.lock_edit!(mandataire)).to be true
        expect(market_application.reload.edit_lock_holder).to eq(mandataire)
      end
    end

    it 'decides against the database rather than a stale copy of the application' do
      stale_copy = MarketApplication.find(market_application.id)
      market_application.lock_edit!(co_traitant)

      expect(stale_copy.lock_edit!(mandataire)).to be false
    end

    it 'leaves the last update of the application untouched' do
      expect { market_application.lock_edit!(mandataire) }.not_to(change { market_application.reload.updated_at })
    end

    it 'keeps the edit session token of the user who takes their own lock back' do
      market_application.lock_edit!(mandataire)
      token = market_application.edit_lock_token
      market_application.unlock_edit!(mandataire)

      market_application.lock_edit!(mandataire)

      expect(market_application.reload.edit_lock_token).to eq(token)
    end

    it 'starts a new edit session token when someone else takes the lock' do
      market_application.lock_edit!(co_traitant)
      token = market_application.edit_lock_token
      market_application.unlock_edit!(co_traitant)

      market_application.lock_edit!(mandataire)

      expect(market_application.reload.edit_lock_token).to be_present
      expect(market_application.edit_lock_token).not_to eq(token)
    end
  end

  describe '#unlock_edit!' do
    it 'frees the application locked by the user' do
      market_application.lock_edit!(mandataire)

      market_application.unlock_edit!(mandataire)

      expect(market_application.reload.edit_lock_holder).to be_nil
      expect(market_application.lock_edit!(co_traitant)).to be true
    end

    it 'leaves alone the lock held by someone else' do
      market_application.lock_edit!(co_traitant)

      market_application.unlock_edit!(mandataire)

      expect(market_application.reload.edit_lock_holder).to eq(co_traitant)
    end

    it 'frees the lock only if it was not extended since the given end of session' do
      market_application.lock_edit!(mandataire)
      first_end = market_application.edit_locked_until

      travel 1.minute do
        market_application.lock_edit!(mandataire)
        market_application.unlock_edit!(mandataire, locked_until: first_end)

        expect(market_application.reload.edit_lock_holder).to eq(mandataire)
      end
    end

    it 'frees the lock when the given end of session is still the current one' do
      market_application.lock_edit!(mandataire)

      market_application.unlock_edit!(mandataire, locked_until: market_application.reload.edit_locked_until)

      expect(market_application.reload.edit_lock_holder).to be_nil
    end
  end

  describe '#edit_locked_by_someone_else?' do
    it 'is false on a free application' do
      expect(market_application.edit_locked_by_someone_else?(mandataire)).to be false
    end

    it 'is false for the holder of the lock' do
      market_application.lock_edit!(mandataire)

      expect(market_application.edit_locked_by_someone_else?(mandataire)).to be false
    end

    it 'is true while someone else holds the lock' do
      market_application.lock_edit!(co_traitant)

      expect(market_application.edit_locked_by_someone_else?(mandataire)).to be true
    end

    it 'is false once the lock of someone else has expired' do
      market_application.lock_edit!(co_traitant)

      travel(MarketApplication::EDIT_SESSION_TIMEOUT + 1.second) do
        expect(market_application.edit_locked_by_someone_else?(mandataire)).to be false
      end
    end
  end

  describe '#stale_edit_lock_token?' do
    before { market_application.lock_edit!(mandataire) }

    it 'accepts the token of the current edit session' do
      expect(market_application.stale_edit_lock_token?(market_application.edit_lock_token)).to be false
    end

    it 'flags the token of a previous edit session' do
      expect(market_application.stale_edit_lock_token?('previous-session')).to be true
    end

    it 'accepts a request that carries no token at all' do
      expect(market_application.stale_edit_lock_token?(nil)).to be false
    end
  end
end
