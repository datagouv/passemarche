# frozen_string_literal: true

module Candidate
  class ApplicationChoicesController < Candidate::ApplicationController
    include Candidate::GroupementFeatureGuard
    include Candidate::WizardRoutable

    prepend_before_action :find_market_application
    before_action :redirect_if_mode_not_chosen

    def show
      @presenter = Candidate::ApplicationChoicePresenter.new(@market_application, current_candidate)
    end

    def create
      result = Candidate::StartAdditionalApplication.call(
        market_application: @market_application,
        application_mode: params[:application_mode]
      )

      return redirect_to next_required_wizard_step_path(result.market_application) if result.success?

      redirect_to application_choice_candidate_market_application_path(@market_application.identifier),
        alert: result.errors.flat_map { |_attribute, messages| messages }.to_sentence
    end

    private

    def find_market_application
      @market_application = MarketApplication.find_by!(identifier: params[:identifier])
    end

    def redirect_if_mode_not_chosen
      return if @market_application.application_mode.present?

      redirect_to next_required_wizard_step_path(@market_application)
    end
  end
end
