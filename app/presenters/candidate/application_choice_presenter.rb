# frozen_string_literal: true

module Candidate
  class ApplicationChoicePresenter
    def initialize(market_application, user)
      @market_application = market_application
      @user = user
    end

    def market
      @market ||= DashboardMarketPresenter.collection([public_market], candidate_applications).first
    end

    def available_modes
      @available_modes ||= market_application.startable_application_modes
    end

    private

    attr_reader :market_application, :user

    delegate :public_market, :siret, to: :market_application

    def candidate_applications
      MarketApplication.for_user(user).for_siret(siret).where(public_market:)
    end
  end
end
