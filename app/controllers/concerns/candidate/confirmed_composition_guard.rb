# frozen_string_literal: true

module Candidate
  module ConfirmedCompositionGuard
    extend ActiveSupport::Concern
    include Candidate::WizardRoutable

    included do
      before_action :redirect_unless_composition_confirmed
    end

    private

    def redirect_unless_composition_confirmed
      return if grouping.composition_confirmed?

      redirect_to next_required_wizard_step_path(@market_application)
    end
  end
end
