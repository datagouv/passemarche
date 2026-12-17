# frozen_string_literal: true

module Candidate
  class GroupingDashboardsController < Candidate::ApplicationController
    include Candidate::GroupementFeatureGuard
    include Candidate::GroupingMemberGuard
    include Candidate::ConfirmedCompositionGuard

    def show
      @presenter = presenter
      @edit_locked_member = edit_locked_member
    end

    private

    def edit_locked_member
      return if params[:modification_en_cours].blank?

      member = visible_co_traitants.includes(:market_application).find_by(id: params[:modification_en_cours])
      member if member&.market_application&.edit_locked_by_someone_else?(current_candidate)
    end

    def visible_co_traitants
      members = grouping.grouping_members.co_traitant
      current_grouping_member.co_traitant? ? members.where(id: current_grouping_member.id) : members
    end

    def presenter
      @presenter ||= Candidate::GroupingDashboardPresenter.new(@market_application, grouping:, current_member: current_grouping_member)
    end
  end
end
