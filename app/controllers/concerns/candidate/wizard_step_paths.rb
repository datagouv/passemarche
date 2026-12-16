# frozen_string_literal: true

module Candidate
  module WizardStepPaths
    DEDICATED_STEP_ROUTES = %i[
      application_mode lot_selection_mode grouping_legal_type grouping_composition company_identification lot_selection
    ].freeze

    private

    def wizard_step_path(market_application, step)
      identifier = market_application.identifier
      return public_send(:"#{step}_candidate_market_application_path", identifier) if DEDICATED_STEP_ROUTES.include?(step)

      step_candidate_market_application_path(identifier, step)
    end
  end
end
