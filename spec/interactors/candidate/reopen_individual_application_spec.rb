# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Candidate::ReopenIndividualApplication, type: :interactor do
  let(:public_market) { create(:public_market, :completed) }
  let(:siret) { '73282932000074' }
  let!(:solo_application) do
    create(:market_application, :completed, public_market:, siret:, application_mode: :solo)
  end
  let(:token) { solo_application.generate_token_for(:individual_reopening) }

  before { allow(SiretValidator).to receive(:valid?).and_return(true) }

  it 'reopens the transmitted individual application with the token given to the editor' do
    result = described_class.call(market_application: solo_application, token:)

    expect(result).to be_success
    expect(solo_application.reload).not_to be_completed
    expect(solo_application).to be_sync_pending
  end

  it 'accepts the token only once' do
    described_class.call(market_application: solo_application, token:)
    solo_application.update_columns(completed_at: Time.current)

    expect(described_class.call(market_application: solo_application, token:)).to be_failure
  end

  it 'refuses without a valid token' do
    result = described_class.call(market_application: solo_application, token: 'forged')

    expect(result).to be_failure
    expect(solo_application.reload).to be_completed
  end

  it 'refuses the token of another application' do
    other_application = create(:market_application, :completed, public_market:, siret: '80245139601003',
      application_mode: :solo)

    result = described_class.call(market_application: solo_application,
      token: other_application.generate_token_for(:individual_reopening))

    expect(result).to be_failure
  end

  it 'refuses after the deadline' do
    issued_token = token
    public_market.update_column(:deadline, 1.day.ago)

    result = described_class.call(market_application: solo_application.reload, token: issued_token)

    expect(result).to be_failure
    expect(solo_application.reload).to be_completed
  end

  it 'refuses a grouping application' do
    groupement_application = create(:market_application, :completed, public_market:, siret:, application_mode: :groupement)

    result = described_class.call(market_application: groupement_application,
      token: groupement_application.generate_token_for(:individual_reopening))

    expect(result).to be_failure
  end

  it 'refuses while the application is being sent to the platform' do
    solo_application.update_columns(sync_status: MarketApplication.sync_statuses[:sync_processing])

    result = described_class.call(market_application: solo_application, token:)

    expect(result).to be_failure
    expect(solo_application.reload).to be_completed
  end

  it 'refuses when the deadline passes while waiting for the lock' do
    issued_token = token
    allow(solo_application).to receive(:with_lock).and_wrap_original do |original, &block|
      public_market.update_column(:deadline, 1.minute.ago)
      original.call(&block)
    end

    result = described_class.call(market_application: solo_application, token: issued_token)

    expect(result).to be_failure
    expect(solo_application.reload).to be_completed
  end

  it 'gives back the lots locked by the platform' do
    solo_application.update_columns(lots_locked: true, lots_changed_by_platform_at: 1.day.ago)

    described_class.call(market_application: solo_application, token: solo_application.generate_token_for(:individual_reopening))

    expect(solo_application.reload).not_to be_lots_locked
  end
end
