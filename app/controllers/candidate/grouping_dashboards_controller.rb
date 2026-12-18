# frozen_string_literal: true

module Candidate
  class GroupingDashboardsController < Candidate::ApplicationController
    include Candidate::GroupementFeatureGuard
    include Candidate::GroupingMemberGuard
    include Candidate::ConfirmedCompositionGuard

    def show
      @presenter = presenter
    end

    private

    def presenter
      @presenter ||= Candidate::GroupingDashboardPresenter.new(@market_application, grouping:, current_member: current_grouping_member)
    end
  end
end
