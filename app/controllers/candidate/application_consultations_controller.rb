# frozen_string_literal: true

module Candidate
  class ApplicationConsultationsController < Candidate::ApplicationController
    include Candidate::WizardRoutable

    allow_mandataire_delegation only: :show

    prepend_before_action :find_market_application
    before_action :require_viewable_application

    def show
      @presenter = MarketApplicationPresenter.new(@market_application)
      @grouping_dashboard_path = grouping_member_dashboard_path(@market_application) ||
                                 solo_grouping_dashboard_path(@market_application)
    end

    private

    def solo_grouping_dashboard_path(market_application)
      grouping_application = market_application.groupement_counterpart
      return nil if grouping_application.nil?

      confirmed_grouping_dashboard_path(grouping_application)
    end

    def find_market_application
      @market_application = MarketApplication.find_by!(identifier: params[:identifier])
    rescue ActiveRecord::RecordNotFound
      redirect_to candidate_dashboard_path, alert: t('candidate.application_consultations.not_found')
    end

    def require_viewable_application
      return if @market_application&.completed_at? || @market_application&.part_of_grouping?

      redirect_to candidate_dashboard_path, alert: t('candidate.application_consultations.not_accessible')
    end
  end
end
