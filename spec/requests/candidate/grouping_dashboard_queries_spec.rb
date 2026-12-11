# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Candidate::GroupingDashboards queries', type: :request do
  let(:public_market) { create(:public_market, :completed) }
  let!(:lot) { create(:lot, public_market:) }
  let(:mandataire_application) { create(:market_application, public_market:, application_mode: :groupement) }
  let(:grouping) { create(:grouping, public_market:, legal_type: :conjoint, mandataire_market_application: mandataire_application) }

  before do
    allow(SiretValidator).to receive(:valid?).and_return(true)
    allow(FeatureFlags::Groupement).to receive(:enabled?).and_return(true)
    mandataire_application.lots << lot
    sign_in_as_candidate(create(:user, email: 'mandataire@example.com'), mandataire_application)
  end

  def add_members(count, offset)
    count.times do |index|
      siret = format('802451396%05d', index + offset)
      application = create(:market_application, public_market:, siret:, application_mode: :groupement)
      create(:grouping_member, :co_traitant, grouping:, market_application: application, siret:, status: :to_complete,
        invitation_token: "token-#{index + offset}", invitation_token_created_at: 1.day.ago, lots_removed_at: Time.current)
    end
  end

  def market_loads_for_dashboard
    count = 0
    callback = ->(*, payload) { count += 1 if payload[:sql].include?('FROM "public_markets"') }
    ActiveSupport::Notifications.subscribed(callback, 'sql.active_record') do
      get grouping_dashboard_candidate_market_application_path(mandataire_application.identifier)
    end
    expect(response).to have_http_status(:ok)

    count
  end

  it 'does not load the market once more for each co-traitant who lost lots' do
    add_members(1, 10)
    loads_with_one_member = market_loads_for_dashboard
    add_members(3, 20)

    expect(market_loads_for_dashboard).to eq(loads_with_one_member)
  end
end
