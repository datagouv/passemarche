# frozen_string_literal: true

module GroupingDashboardHelper
  def grouping_application_edit_path(identifier, market_with_lots:)
    return lot_selection_candidate_market_application_path(identifier) if market_with_lots

    step_candidate_market_application_path(identifier, :market_information)
  end
end
