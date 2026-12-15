# frozen_string_literal: true

module Candidate
  class LotSelectionModesController < Candidate::ApplicationController
    include Candidate::GroupementFeatureGuard
    include Candidate::MarketApplicationGuard
    include Candidate::MandataireGroupingGuard

    before_action :redirect_if_no_lots, only: [:show]

    def show
      @presenter = Candidate::LotSelectionModePresenter.new(@market_application)
    end

    def update
      result = Candidate::ChangeLotSelectionModes.call(
        market_application: @market_application, lot_modes: lot_modes_param, confirmed: params[:confirmed].present?,
        access: current_access
      )

      return handle_success(result) if result.success?

      pending_lots_change = result.lots_change if result.confirmation_required
      @presenter = Candidate::LotSelectionModePresenter.new(
        @market_application, submitted_lot_modes: lot_modes_param, pending_lots_change:
      )
      @errors = result.errors
      render :show, status: :unprocessable_content
    end

    private

    def lot_modes_param
      params.fetch(:lot_modes, {}).permit!
    end

    def redirect_if_no_lots
      return if @market_application.public_market.lots.any?

      redirect_to grouping_legal_type_candidate_market_application_path(@market_application.identifier)
    end

    def handle_success(result)
      grouping_application = @market_application.confirmed_mandataire_grouping_application
      return redirect_to grouping_legal_type_candidate_market_application_path(@market_application.identifier) unless grouping_application

      flash[:notice] = t('candidate.lot_selection_modes.lots_change_saved') if result.lots_change&.impacts.present?
      redirect_to grouping_dashboard_candidate_market_application_path(grouping_application.identifier)
    end
  end
end
