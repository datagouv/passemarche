# frozen_string_literal: true

module Candidate
  class GroupingReopeningsController < Candidate::ApplicationController
    include Candidate::GroupementFeatureGuard
    include Candidate::MandataireGroupingGuard

    before_action :redirect_unless_reopenable, only: :show

    def show
      @presenter = Candidate::GroupingDashboardPresenter.new(@market_application, grouping:)
    end

    def create
      result = ReopenGrouping.call(grouping:)
      return redirect_to dashboard_path if result.success?

      redirect_to dashboard_path, alert: result.message
    end

    private

    def dashboard_path
      grouping_dashboard_candidate_market_application_path(@market_application.identifier)
    end

    def redirect_unless_reopenable
      return if grouping.reopenable?

      redirect_to dashboard_path
    end
  end
end
