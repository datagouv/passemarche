# frozen_string_literal: true

module Candidate
  class GroupingMemberEditionsController < Candidate::ApplicationController
    include Candidate::GroupementFeatureGuard
    include Candidate::MandataireGroupingGuard
    include Candidate::ConfirmedCompositionGuard

    def create
      co_traitant = grouping.grouping_members.co_traitant.find(params[:grouping_member_id])
      result = Candidate::StartMandataireEdition.call(grouping_member: co_traitant)

      return redirect_to grouping_dashboard_candidate_market_application_path(@market_application.identifier), alert: result.message if result.failure?

      redirect_to wizard_step_path(result.market_application, co_traitant.form_entry_step)
    end
  end
end
